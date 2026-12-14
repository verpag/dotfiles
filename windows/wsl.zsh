# zsh in Ubuntu (WSL): Homebrew, and the macOS commands done the Windows way.
# ~/.zshrc.local loads this file; setup-ubuntu.sh adds the line.

eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
fpath=("$HOMEBREW_PREFIX/share/zsh-completions" $fpath)
typeset -U path PATH
export PATH="$HOME/.local/bin:$PATH"

# Windows Terminal uses the same Nerd Font as iTerm2 on the Mac.
[[ -n $WT_SESSION ]] && DOTFILES_ICONS=1

# Alt+arrows move by word (Windows Terminal sends these codes)
bindkey '^[[1;3C' forward-word
bindkey '^[[1;3D' backward-word

# ── macOS commands, done the Windows way ─────────────────────────────────
pbcopy()  { iconv -f UTF-8 -t UTF-16LE | clip.exe; }
pbpaste() { powershell.exe -NoProfile -Command '[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-Clipboard -Raw' | tr -d '\r'; }
open() {
  local t="${1:-.}"
  [[ -e $t ]] && t="$(wslpath -w -- "$t")"
  explorer.exe "$t" || true     # explorer.exe reports 1 even when it worked
}
# Files on a Windows drive go to the Recycle Bin, Linux files to the Linux trash.
trash() {
  (( $# )) || { echo "usage: trash <files>"; return 1 }
  local f
  for f in "$@"; do
    if [[ ${f:A} == /mnt/[a-z]/* ]]; then
      TRASH_PATH="$(wslpath -w -- "${f:A}")" WSLENV="TRASH_PATH:$WSLENV" powershell.exe -NoProfile -Command '
        Add-Type -AssemblyName Microsoft.VisualBasic
        $p = $env:TRASH_PATH; $fs = [Microsoft.VisualBasic.FileIO.FileSystem]
        if (Test-Path -LiteralPath $p -PathType Container) { $fs::DeleteDirectory($p, "OnlyErrorDialogs", "SendToRecycleBin") }
        else { $fs::DeleteFile($p, "OnlyErrorDialogs", "SendToRecycleBin") }'
    else
      gio trash -- "$f"
    fi
  done
}
unfunction cdf 2>/dev/null     # needs Finder
shortcut localip  "hostname -I" "this Ubuntu's address"
shortcut flushdns "ipconfig.exe /flushdns" "clear the Windows DNS cache"
shortcut lock     "rundll32.exe user32.dll,LockWorkStation" "lock the screen"
unalias showhidden hidehidden battery 2>/dev/null
unset 'SHORTCUT[showhidden]' 'SHORTCUT[hidehidden]' 'SHORTCUT[battery]'
