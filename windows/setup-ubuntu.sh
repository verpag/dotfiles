#!/bin/bash
# Sets up zsh in Ubuntu (WSL) from this repo. install.ps1 runs it; it is safe to run again.
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"
BREW=/home/linuxbrew/.linuxbrew/bin/brew
BACKUP="$HOME/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

command -v zsh >/dev/null && command -v cc >/dev/null && command -v curl >/dev/null || {
  sudo apt-get update
  sudo apt-get install -y zsh build-essential procps curl file git
}
[[ -x $BREW ]] || /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$($BREW shellenv bash)"
# Windows draws the text, so the font is installed there and not here.
grep -v '^cask ' "$DOTFILES/Brewfile" | brew bundle --no-upgrade --file=-

for file in "$DOTFILES/zsh/zshrc" "$DOTFILES"/zsh/conf.d/*.zsh "$DOTFILES/windows/wsl.zsh"; do
  zsh -n "$file"
done

if [[ "$(readlink "$HOME/.zshrc" || true)" != "$DOTFILES/zsh/zshrc" ]]; then
  if [[ -e "$HOME/.zshrc" ]]; then
    mkdir -p "$BACKUP"
    cp -pL "$HOME/.zshrc" "$BACKUP/.zshrc"
    echo "the previous .zshrc is in $BACKUP"
  fi
  ln -sfn "$DOTFILES/zsh/zshrc" "$HOME/.zshrc"
fi
[[ -e "$HOME/dotfiles" ]] || ln -s "$DOTFILES" "$HOME/dotfiles"

# ~/.zshrc.local stays personal; it only gets one line that loads wsl.zsh.
if ! grep -qs 'windows/wsl.zsh' "$HOME/.zshrc.local"; then
  { echo 'source "$DOTFILES/windows/wsl.zsh"'; cat "$HOME/.zshrc.local" 2>/dev/null || true; } > "$HOME/.zshrc.local.new"
  mv "$HOME/.zshrc.local.new" "$HOME/.zshrc.local"
fi
[[ "$(getent passwd "$USER" | cut -d: -f7)" == */zsh ]] || chsh -s "$(command -v zsh)"
echo "Ubuntu is ready"
