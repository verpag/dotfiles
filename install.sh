#!/bin/bash
# Installs these dotfiles on macOS or Linux (including WSL).
#
#   ./install.sh              install everything
#   ./install.sh --no-brew    skip installing the programs with Homebrew
#   ./install.sh --uninstall  undo what this script did
#
# It does not delete anything: every file it replaces is first copied to
# ~/dotfiles-backup/<date>/, and --uninstall puts the previous .zshrc back.

set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd -P)"
BACKUP_ROOT="$HOME/dotfiles-backup"
STATE_DIR="$HOME/.config/dotfiles"
ITERM_PROFILES="$HOME/Library/Application Support/iTerm2/DynamicProfiles"
ITERM_DOMAIN="com.googlecode.iterm2"
MAIN_GUID="77824A48-C3DE-4E79-9014-CFC99FB57676"   # the "Main" profile in iterm2/profiles

INSTALL_BREW=1
MODE=install

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '    \033[33m%s\033[0m\n' "$*" >&2; }
die()  { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
}

iterm_running() { pgrep -xq iTerm2; }

# link <file in the repo> <place in the home folder>
link() {
  local target="$1" place="$2"
  if [[ -L "$place" && "$(readlink "$place")" == "$target" ]]; then
    info "already linked  $place"
    return
  fi
  if [[ -e "$place" || -L "$place" ]]; then
    if [[ -f "$place" ]]; then
      mkdir -p "$BACKUP_DIR"
      cp -p "$place" "$BACKUP_DIR/$(basename "$place")"
    fi
    rm "$place"
    info "replaced        $place (previous copy saved in $BACKUP_DIR)"
  fi
  mkdir -p "$(dirname "$place")"
  ln -s "$target" "$place"
}

# A file with a syntax error must never replace a working .zshrc.
check_config() {
  local file
  for file in "$DOTFILES/zsh/zshrc" "$DOTFILES"/zsh/conf.d/*.zsh; do
    zsh -n "$file" 2>/dev/null || die "Syntax error in ${file#"$DOTFILES"/} — nothing was changed."
  done
}

# iTerm2 rewrites a profile file when the profile is changed in its Settings
# window, and can leave it with only a handful of keys. Say so before linking.
check_profiles() {
  local file
  for file in "$DOTFILES"/iterm2/profiles/*.json; do
    if ! grep -q '"Ansi 0 Color"' "$file"; then
      warn "${file#"$DOTFILES"/} has no colours in it — iTerm2 probably rewrote it."
      warn "Build all three profiles again with:  python3 iterm2/build-profiles.py"
    fi
  done
}

# The profiles inherit from an iTerm2 profile they name as their parent (see
# iterm2/build-profiles.py). If there is no profile of that name, iTerm2
# complains at every start.
check_parent_profile() {
  local parent profiles
  parent="$(sed -n 's/.*"Dynamic Profile Parent Name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
            "$DOTFILES/iterm2/profiles/1-main.json" | head -1)"
  [[ -n "$parent" ]] || return 0
  profiles="$(defaults read "$ITERM_DOMAIN" "New Bookmarks" 2>/dev/null)" || return 0
  if ! grep -qE "^[[:space:]]*Name = \"?${parent}\"?;" <<<"$profiles"; then
    warn "iTerm2 has no profile named \"$parent\". The profiles here inherit from it, so iTerm2"
    warn "would complain at every start. Give a profile that name, or change PARENT_NAME in"
    warn "iterm2/build-profiles.py, run that script, and run ./install.sh again."
  fi
}

install_programs() {
  say "Installing the programs these dotfiles use"
  if command -v brew >/dev/null; then
    brew bundle --file="$DOTFILES/Brewfile" --no-upgrade ||
      warn "Homebrew could not install everything. Run ./install.sh again later."
  else
    warn "Homebrew is not installed, so the programs in Brewfile are missing."
    warn "Install it from https://brew.sh and run ./install.sh again."
  fi
}

install_shell() {
  say "Linking the shell configuration"
  if [[ ! -e "$HOME/.zshrc.local" && -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]]; then
    # Keep whatever the old .zshrc set up (version managers, PATH, …) working.
    cp -p "$HOME/.zshrc" "$HOME/.zshrc.local"
    info "created         ~/.zshrc.local — a copy of your previous .zshrc"
  fi
  link "$DOTFILES/zsh/zshrc" "$HOME/.zshrc"
  info "personal settings belong in ~/.zshrc.local (it is not part of the repo)"
}

install_iterm() {
  if [[ ! -d "$ITERM_PROFILES" && ! -d /Applications/iTerm.app ]]; then
    info "iTerm2 was not found, skipping its profiles"
    return
  fi
  say "Linking the iTerm2 profiles"
  check_profiles
  check_parent_profile
  local profile
  for profile in "$DOTFILES"/iterm2/profiles/*.json; do
    link "$profile" "$ITERM_PROFILES/$(basename "$profile")"
  done

  # Make "Main" the profile for new windows — unless one of these themes already
  # is: which of them you picked is not for the installer to decide again.
  # The profile that was the default before is remembered for --uninstall.
  mkdir -p "$STATE_DIR"
  local current
  current="$(defaults read "$ITERM_DOMAIN" "Default Bookmark Guid" 2>/dev/null || true)"
  if [[ -n "$current" ]] && grep -qE "\"Guid\"[[:space:]]*:[[:space:]]*\"$current\"" "$DOTFILES"/iterm2/profiles/*.json; then
    info "one of these themes is already the profile for new windows, so it was left as it is"
  else
    if [[ -n "$current" && ! -f "$STATE_DIR/iterm2-default-before" ]]; then
      printf '%s' "$current" > "$STATE_DIR/iterm2-default-before"
    fi
    if defaults write "$ITERM_DOMAIN" "Default Bookmark Guid" -string "$MAIN_GUID"; then
      info 'new windows now use the "Main" profile (others: Tokyo Night, Dracula)'
      if iterm_running; then
        warn "iTerm2 is running, and it only picks up the new profile when it starts."
        warn "Quit and reopen it before opening new windows: until then they use"
        warn "the old profile, whose font has no icons."
      fi
    else
      warn "Could not make \"Main\" the profile for new windows. In iTerm2:"
      warn "Settings → Profiles → Main → Other Actions → Set as Default."
    fi
  fi
}

uninstall() {
  say "Removing the links this script made"
  local place
  for place in "$HOME/.zshrc" "$ITERM_PROFILES"/*.json; do
    if [[ -L "$place" && "$(readlink "$place")" == "$DOTFILES"/* ]]; then
      rm "$place"
      info "removed         $place"
    fi
  done
  # Put the previous .zshrc back from the newest backup that has one (the
  # backup folders are named by date, so the newest sorts first) — but never
  # over a .zshrc that is there now and is not ours.
  if [[ ! -e "$HOME/.zshrc" ]]; then
    ls -d "$BACKUP_ROOT"/*/ 2>/dev/null | sort -r |
      while read -r dir; do
        if [[ -f "$dir/.zshrc" ]]; then
          cp -p "$dir/.zshrc" "$HOME/.zshrc"
          info "restored        ~/.zshrc from $dir"
          break
        fi
      done || true
  fi
  if [[ "$(uname)" == Darwin && -f "$STATE_DIR/iterm2-default-before" ]]; then
    if iterm_running; then
      warn "Quit iTerm2 and run ./install.sh --uninstall again to restore its default profile."
    elif defaults write "$ITERM_DOMAIN" "Default Bookmark Guid" -string "$(cat "$STATE_DIR/iterm2-default-before")"; then
      rm "$STATE_DIR/iterm2-default-before"
      info "restored        the previous iTerm2 default profile"
    else
      warn "Could not restore the previous iTerm2 default profile; set it in Settings → Profiles."
    fi
  fi
  info "~/.zshrc.local is yours and was left alone"
}

case "$(uname)" in
  Darwin) ;;
  Linux) INSTALL_BREW=0 ;;
  *) die "Use windows/install-orchestra.ps1 for PowerShell." ;;
esac

for arg in "$@"; do
  case "$arg" in
    --no-brew)   INSTALL_BREW=0 ;;
    --uninstall) MODE=uninstall ;;
    -h|--help)   usage; exit 0 ;;
    *)           die "Unknown option: $arg (try --help)" ;;
  esac
done

if [[ "$MODE" == uninstall ]]; then
  uninstall
  say "Done"
  exit 0
fi

BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"   # created only if something needs a copy

check_config
[[ "$INSTALL_BREW" == 1 ]] && install_programs
install_shell
if [[ "$(uname)" == Darwin ]]; then install_iterm; fi

say "Done"
info 'Open a new terminal window and type cheat to see every shortcut.'
if [[ -d "$BACKUP_DIR" ]]; then
  info "Backups of anything that was replaced: $BACKUP_DIR"
fi
