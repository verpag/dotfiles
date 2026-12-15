#!/usr/bin/env bash
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/test home"
mkdir -p "$HOME" "$tmp/bin"
printf '#!/bin/sh\necho Linux\n' > "$tmp/bin/uname"
chmod +x "$tmp/bin/uname"
export PATH="$tmp/bin:$PATH"
printf 'export LOCAL_TEST=ok\n' > "$HOME/.zshrc"
for n in 1 2; do bash "$root/install.sh" --no-brew >/dev/null; done
test "$(readlink "$HOME/.zshrc")" = "$root/zsh/zshrc"
test ! -e "$HOME/Library"
zsh -fic 'source ~/.zshrc; [[ $LOCAL_TEST == ok ]] && (( $+functions[ai] )) && EDITOR=echo config ai'
bash "$root/install.sh" --uninstall >/dev/null
grep -q LOCAL_TEST "$HOME/.zshrc"
echo 'Linux install branch passed'
