#!/usr/bin/env bash
set -eu
export PATH="$HOME/.local/bin:$HOME/.grok/bin:$PATH"
mkdir -p "$HOME/.local/bin"
cd "$HOME"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if ! command -v starship >/dev/null; then
    (curl -fsSL https://starship.rs/install.sh -o "$tmp/starship" &&
     sh "$tmp/starship" -y -b "$HOME/.local/bin") || echo 'Starship installation failed' >&2
fi
for tool in codex gemini; do
    location=$(command -v "$tool" || true)
    case "$location" in
        ""|/mnt/[a-z]/*) ;;
        *) continue ;;
    esac
    case "$tool" in
        codex) package=@openai/codex ;;
        gemini) package=@google/gemini-cli ;;
    esac
    PATH=/usr/bin:/bin /usr/bin/npm install -g --prefix "$HOME/.local" "$package" || echo "$tool installation failed" >&2
done
if ! command -v grok >/dev/null; then
    (curl -fsSL https://x.ai/cli/install.sh -o "$tmp/grok" &&
     bash "$tmp/grok") || echo 'Grok installation failed' >&2
fi
if [[ ${1:-} == bridge && ! -e "$HOME/.local/bin/zcode" && ! -L "$HOME/.local/bin/zcode" ]]; then
    cat > "$tmp/zcode" <<'WRAPPER'
#!/bin/sh
export ZCODE_BUILTIN_PROVIDER_CONFIG_FILE='C:\Program Files\ZCode\resources\config\provider\zcode-builtin.json'
export WSLENV="ZCODE_BUILTIN_PROVIDER_CONFIG_FILE${WSLENV:+:$WSLENV}"
exec '/mnt/c/Program Files/nodejs/node.exe' 'C:\Program Files\ZCode\resources\glm\zcode.cjs' "$@"
WRAPPER
    chmod 755 "$tmp/zcode"
    if "$tmp/zcode" --version; then
        cp -n "$tmp/zcode" "$HOME/.local/bin/zcode"
    fi
fi
hash -r
for tool in codex gemini grok starship zcode; do
    "$tool" --version || echo "$tool unavailable"
done
zsh -lic 'ai status; whence -w edit config zshrc; readlink ~/.zshrc'
