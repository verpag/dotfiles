#!/bin/bash
# Exercise both directions over a local stand-in for the SSH connection.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/mac" PEER_HOME="$tmp/peer" PATH="$tmp/bin:$PATH"
export GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
mkdir -p "$HOME/dotfiles" "$PEER_HOME" "$tmp/bin"
cat > "$tmp/bin/ssh" <<'SH'
#!/bin/sh
while [ "$1" != colors-wsl ]; do [ "$#" -gt 0 ] || exit 2; shift; done
shift
export HOME="$PEER_HOME"
cd "$HOME"
exec sh -c "$1"
SH
chmod +x "$tmp/bin/ssh"
cd "$HOME/dotfiles"
git init -q -b sync/terminal-20261215
echo secret.local > .gitignore
git add .gitignore
git commit -qm init
git clone -q . "$PEER_HOME/dotfiles"
git remote add colors colors-wsl:dotfiles
peer() { git -C "$PEER_HOME/dotfiles" "$@"; }
sync_test() { python3 "$root/bin/sync-colors.py" "$@"; }
blocked() { if sync_test; then exit 1; fi; }
sync_test
echo private > secret.local
echo a > file; git add file; git commit -qm mac
sync_test --check
test ! -f "$PEER_HOME/dotfiles/file"
sync_test
test ! -f "$PEER_HOME/dotfiles/secret.local"
peer commit --allow-empty -qm peer
sync_test
test "$(git rev-parse HEAD)" = "$(peer rev-parse HEAD)"
echo dirty >> file
blocked
git commit -qam local
peer switch -qc other
blocked
peer switch -q sync/terminal-20261215
peer commit --allow-empty -qm divergent
blocked
test "$(git rev-parse HEAD)" != "$(peer rev-parse HEAD)"
echo PASS
