#!/bin/bash
# Runs install.sh against a throwaway home folder: a fresh install, an install
# over an existing .zshrc, installing a second time, --uninstall, and what
# happens when the configuration or an iTerm2 profile is damaged.
#
#   bash tests/install_test.sh
#
# Your own home folder and iTerm2 settings are not touched: the installer runs
# with HOME set to a scratch folder, and a stand-in for `defaults` records its
# calls in a log instead of writing to the iTerm2 preferences.

set -uo pipefail

DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"
tmp="${TMPDIR:-/tmp}"; tmp="${tmp%/}"
scratch="$(mktemp -d "$tmp/dotfiles-install.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT

export HOME="$scratch/home"
export DEFAULTS_LOG="$scratch/defaults.log"
export CURRENT_GUID="00000000-OLD0-4000-8000-000000000000"   # the profile iTerm2 opens new windows with
mkdir -p "$HOME" "$scratch/bin" "$scratch/bin-failing"
profiles="$HOME/Library/Application Support/iTerm2/DynamicProfiles"
state="$HOME/.config/dotfiles/iterm2-default-before"
MAIN_GUID="77824A48-C3DE-4E79-9014-CFC99FB57676"   # the "Main" profile
TOKYO_GUID="0862EE31-A445-4CAC-8577-FBE3EF8AC8C9"

# Stand-ins for macOS `defaults`. The first logs the call and answers `read`
# with the current default profile and with iTerm2's list of profiles; the
# second fails, for the day the iTerm2 preferences cannot be written to.
cat > "$scratch/bin/defaults" <<'EOF'
#!/bin/bash
echo "defaults $*" >> "$DEFAULTS_LOG"
if [[ "$1" == read && "$3" == "Default Bookmark Guid" ]]; then
  echo "$CURRENT_GUID"
elif [[ "$1" == read && "$3" == "New Bookmarks" ]]; then
  [[ -n "${NO_DEFAULT_PROFILE:-}" ]] || echo '        Name = Default;'
  echo '        Name = Some other profile;'
fi
EOF
printf '#!/bin/bash\necho "defaults $*" >> "$DEFAULTS_LOG"\nexit 1\n' > "$scratch/bin-failing/defaults"
chmod +x "$scratch/bin/defaults" "$scratch/bin-failing/defaults"

# The installer asks `pgrep` whether iTerm2 is running, and leaves the default
# profile alone while it is. The answer would depend on the machine the test
# runs on, so here iTerm2 never is.
for folder in "$scratch/bin" "$scratch/bin-failing"; do
  printf '#!/bin/bash\nexit 1\n' > "$folder/pgrep"
  chmod +x "$folder/pgrep"
done

total=0; failed=0
t() {   # t <description> <shell code that must succeed>
  (( total++ ))
  if eval "$2" >/dev/null 2>&1; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s\n' "$1"
    failed=$(( failed + 1 ))
  fi
}
# run_installer <folder with the `defaults` stand-in> <install.sh> [options]
# The installer's output goes to $out and its exit status to $status.
run_installer() { out="$(PATH="$1:$PATH" bash "$2" "${@:3}" 2>&1)"; status=$?; }
copy_of_repo() {   # copy_of_repo <folder>: the files install.sh needs, to damage them in peace
  mkdir -p "$1"
  cp -R "$DOTFILES/zsh" "$DOTFILES/iterm2" "$DOTFILES/install.sh" "$DOTFILES/Brewfile" "$1/"
}
writes() { grep -c ' write ' "$DEFAULTS_LOG" 2>/dev/null || true; }   # how often the preferences were written

# ── a broken configuration changes nothing ────────────────────────────────
broken="$scratch/broken"
copy_of_repo "$broken"
echo 'if true; then' >> "$broken/zsh/conf.d/20-shortcuts.zsh"   # never closed
run_installer "$scratch/bin" "$broken/install.sh" --no-brew
t "a configuration with a syntax error is refused" '[[ $status == 1 && "$out" == *"Syntax error in zsh/conf.d/20-shortcuts.zsh — nothing was changed."* ]]'
t "…and it has not touched the home folder" '[[ ! -e "$HOME/.zshrc" && ! -e "$profiles" ]]'

# ── install and uninstall again: nothing is left behind ───────────────────
run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "a fresh install ends with the exit status for success" '[[ $status == 0 ]]'
run_installer "$scratch/bin" "$DOTFILES/install.sh" --uninstall
t "installing and uninstalling again leaves no .zshrc behind" '[[ $status == 0 && ! -e "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]]'
t "…and no profile files" '[[ ! -e "$profiles/1-main.json" ]]'
t "…and no remembered default profile, now that it is restored" '[[ ! -e "$state" ]]'

# ── a fresh install ───────────────────────────────────────────────────────
run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "a fresh install succeeds" '[[ $status == 0 ]]'
t "it links ~/.zshrc to the repository" '[[ -L "$HOME/.zshrc" && "$(readlink "$HOME/.zshrc")" == "$DOTFILES/zsh/zshrc" ]]'
t "it leaves no ~/.zshrc.local when there was no .zshrc" '[[ ! -e "$HOME/.zshrc.local" ]]'
t "it links the three iTerm2 profiles" '[[ -L "$profiles/1-main.json" && -L "$profiles/2-tokyo-night.json" && -L "$profiles/3-dracula.json" && "$(readlink "$profiles/1-main.json")" == "$DOTFILES/iterm2/profiles/1-main.json" ]]'
t "it makes Main the profile for new windows" 'grep -q "write com.googlecode.iterm2 Default Bookmark Guid -string $MAIN_GUID" "$DEFAULTS_LOG"'
t "it remembers the previous default profile" '[[ $(<"$state") == "$CURRENT_GUID" ]]'
t "it says nothing about a missing parent profile when there is one" '[[ "$out" != *"has no profile named"* ]]'
t "a new shell loads the linked configuration" 'zsh -ic "(( \$+functions[brief] )) && echo LOADED" 2>/dev/null | grep -q LOADED'

# ── over an existing .zshrc ───────────────────────────────────────────────
rm "$HOME/.zshrc"
printf 'export KEEP_ME=yes\n' > "$HOME/.zshrc"
run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "an install over an existing .zshrc succeeds" '[[ $status == 0 && -L "$HOME/.zshrc" ]]'
t "the old .zshrc is kept as ~/.zshrc.local" '[[ -f "$HOME/.zshrc.local" && $(<"$HOME/.zshrc.local") == "export KEEP_ME=yes" ]]'
t "and a copy of it is put in the backup folder" '[[ $(<"$HOME"/dotfiles-backup/*/.zshrc) == "export KEEP_ME=yes" ]]'

# ── a second install ──────────────────────────────────────────────────────
before=$(( $(ls -d "$HOME"/dotfiles-backup/*/ 2>/dev/null | wc -l) ))
run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "installing a second time succeeds" '[[ $status == 0 ]]'
t "…and makes no new backup, because nothing was replaced" '(( $(ls -d "$HOME"/dotfiles-backup/*/ 2>/dev/null | wc -l) == before ))'
t "…and ~/.zshrc.local is still the one it made before" '[[ $(<"$HOME/.zshrc.local") == "export KEEP_ME=yes" ]]'

# ── uninstall ─────────────────────────────────────────────────────────────
run_installer "$scratch/bin" "$DOTFILES/install.sh" --uninstall
t "uninstalling succeeds" '[[ $status == 0 ]]'
t "it takes the link to the repository away and puts the previous .zshrc back" '[[ -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" && $(<"$HOME/.zshrc") == "export KEEP_ME=yes" ]]'
t "it removes the iTerm2 profiles" '[[ ! -e "$profiles/1-main.json" && ! -e "$profiles/2-tokyo-night.json" && ! -e "$profiles/3-dracula.json" ]]'
t "it restores the previous default profile" 'grep -q "write com.googlecode.iterm2 Default Bookmark Guid -string $CURRENT_GUID" "$DEFAULTS_LOG" && [[ ! -e "$state" ]]'
t "~/.zshrc.local is left alone" '[[ $(<"$HOME/.zshrc.local") == "export KEEP_ME=yes" ]]'

# ── one of these themes is already the profile for new windows ───────────
export CURRENT_GUID="$TOKYO_GUID"
before=$(writes)
run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "when a theme of ours is already the profile for new windows, installing does not replace it" '[[ $status == 0 && "$(writes)" == "$before" && "$out" == *"already the profile for new windows"* ]]'
t "…and nothing is remembered as the previous default profile" '[[ ! -e "$state" ]]'
run_installer "$scratch/bin" "$DOTFILES/install.sh" --uninstall
t "…so uninstalling later leaves the default profile alone as well" '[[ $status == 0 && "$(writes)" == "$before" ]]'
export CURRENT_GUID="00000000-OLD0-4000-8000-000000000000"

# ── a damaged profile, and iTerm2 preferences that cannot be written to ───
# iTerm2 rewrites a profile file when the profile is changed in its Settings
# window, and can leave only a few keys in it.
stripped="$scratch/stripped"
copy_of_repo "$stripped"
printf '{ "Profiles": [ { "Name": "Main", "Guid": "%s" } ] }\n' "$MAIN_GUID" > "$stripped/iterm2/profiles/1-main.json"
run_installer "$scratch/bin-failing" "$stripped/install.sh" --no-brew
t "a profile that has lost its colours is reported" '[[ "$out" == *"iterm2/profiles/1-main.json has no colours in it"* ]]'
t "…together with the command that builds the profiles again" '[[ "$out" == *"python3 iterm2/build-profiles.py"* ]]'
t "when the iTerm2 preferences cannot be written to, the rest is still installed" '[[ $status == 0 && -L "$HOME/.zshrc" ]]'
t "…and it says how to make Main the default by hand" '[[ "$out" == *"Could not make \"Main\" the profile for new windows"* && "$out" == *"Set as Default"* ]]'
t "…and does not claim that it worked" '[[ "$out" != *"new windows now use"* ]]'
t "…and does not complain about a parent profile it could not look up" '[[ "$out" != *"has no profile named"* ]]'

printf '%s' "$CURRENT_GUID" > "$state"   # as an install with working preferences remembers it
run_installer "$scratch/bin-failing" "$stripped/install.sh" --uninstall
t "uninstalling still removes the links when the iTerm2 preferences cannot be written to" '[[ $status == 0 && ! -L "$HOME/.zshrc" ]]'
t "…and it keeps the remembered default profile, so it can be tried again" '[[ -f "$state" ]]'

# ── iTerm2 has no profile for the others to inherit from ──────────────────
NO_DEFAULT_PROFILE=1 run_installer "$scratch/bin" "$DOTFILES/install.sh" --no-brew
t "when iTerm2 has no profile named Default, the installer says so" '[[ "$out" == *"iTerm2 has no profile named \"Default\""* && "$out" == *"PARENT_NAME"* ]]'

# ── help ──────────────────────────────────────────────────────────────────
run_installer "$scratch/bin" "$DOTFILES/install.sh" --help
t "--help explains the options" '[[ $status == 0 && "$out" == *--no-brew* && "$out" == *--uninstall* ]]'

printf '%d/%d checks passed\n' "$(( total - failed ))" "$total"
(( failed == 0 ))
