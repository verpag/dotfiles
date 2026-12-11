#!/bin/bash
# Installs these dotfiles on a Mac.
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
  local profile
  for profile in "$DOTFILES"/iterm2/profiles/*.json; do
    link "$profile" "$ITERM_PROFILES/$(basename "$profile")"
  done

  # Remember the previous default profile, so --uninstall can put it back.
  mkdir -p "$STATE_DIR"
  if [[ ! -f "$STATE_DIR/iterm2-default-before" ]]; then
    defaults read "$ITERM_DOMAIN" "Default Bookmark Guid" > "$STATE_DIR/iterm2-default-before" 2>/dev/null || true
  fi
  defaults write "$ITERM_DOMAIN" "Default Bookmark Guid" -string "$MAIN_GUID"
  info "new windows now use the \"Main\" profile (others: Tokyo Night, Dracula)"
  if iterm_running; then
    warn "iTerm2 is running, and it only reads its profiles when it starts."
    warn "Quit and reopen it before opening new windows: until then they use"
    warn "the old profile, whose font has no icons."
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
  # The backup folders are named by date, so the newest comes first.
  ls -d "$BACKUP_ROOT"/*/ 2>/dev/null | sort -r | while read -r dir; do
    if [[ -f "$dir/.zshrc" ]]; then
      cp -p "$dir/.zshrc" "$HOME/.zshrc"
      info "restored        ~/.zshrc from $dir"
      break
    fi
  done
  if [[ -f "$STATE_DIR/iterm2-default-before" ]]; then
    if iterm_running; then
      warn "Quit iTerm2 and run ./install.sh --uninstall again to restore its default profile."
    else
      defaults write "$ITERM_DOMAIN" "Default Bookmark Guid" -string "$(cat "$STATE_DIR/iterm2-default-before")"
      rm "$STATE_DIR/iterm2-default-before"
      info "restored        the previous iTerm2 default profile"
    fi
  fi
  info "~/.zshrc.local is yours and was left alone"
}

[[ "$(uname)" == Darwin ]] || die "These dotfiles are written for macOS."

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

[[ "$INSTALL_BREW" == 1 ]] && install_programs
install_shell
install_iterm

say "Done"
info 'Open a new iTerm2 window and type cheat to see every shortcut.'
[[ -d "$BACKUP_DIR" ]] && info "Backups of anything that was replaced: $BACKUP_DIR"
