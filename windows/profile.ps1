# PowerShell 7 with the same prompt and shortcuts as zsh on the Mac.
# install.ps1 makes $PROFILE load this file, so edits here apply directly.
$Dotfiles = Split-Path -Parent $PSScriptRoot

# ── Prompt ──────────────────────────────────────────────
$env:STARSHIP_CONFIG = "$Dotfiles\starship\starship.toml"   # same prompt as the Mac
if (Get-Command starship -EA 0) { Invoke-Expression (&starship init powershell) }

# ── Smart cd (z <partial-name>) ─────────────────────────
if (Get-Command zoxide -EA 0) { Invoke-Expression (& { (zoxide init powershell | Out-String) }) }

# ── Autosuggestions & syntax colors (like zsh) ──────────
try { Set-PSReadLineOption -PredictionSource HistoryAndPlugin -PredictionViewStyle InlineView } catch {}
Set-PSReadLineOption -EditMode Windows -BellStyle None
Set-PSReadLineOption -Colors @{
    Command          = '#89b4fa'
    Parameter        = '#f5c2e7'
    String           = '#a6e3a1'
    Operator         = '#94e2d5'
    Variable         = '#cba6f7'
    Number           = '#fab387'
    Comment          = '#6c7086'
    InlinePrediction = '#585b70'
}
Set-PSReadLineKeyHandler -Key Tab        -Function MenuComplete
Set-PSReadLineKeyHandler -Key UpArrow    -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow  -Function HistorySearchForward
Set-PSReadLineKeyHandler -Key RightArrow -Function ForwardChar   # accept suggestion

# ── ls with icons (eza) ─────────────────────────────────
Remove-Item Alias:ls -Force -ErrorAction Ignore
function ls   { if ($args) { eza --icons --group-directories-first @args } else { eza -l --icons --git --time-style=relative --group-directories-first . } }
function ll   { eza -l --icons --git --group-directories-first @args }
function la   { eza -la --icons --git --group-directories-first @args }
function tree { eza --tree --icons --level=2 @args }

# ── Handy mac-like commands ─────────────────────────────
function open  { param($p='.') Invoke-Item $p }
function touch { param($f) if (Test-Path $f) { (Get-Item $f).LastWriteTime = Get-Date } else { New-Item $f -ItemType File | Out-Null } }
function which { param($c) (Get-Command $c).Source }
function ..    { Set-Location .. }

# ── The Mac's shortcuts (read from ~/dotfiles, so they stay in step) ─────
# `gs` + Space becomes `git status -sb`. `cheat` or `cheat git` lists them.
$Shortcut = [ordered]@{}; $ShortcutRows = @()
$_file = "$Dotfiles\zsh\conf.d\20-shortcuts.zsh"
if (Test-Path $_file) {
    $_group = ''
    foreach ($_line in [IO.File]::ReadAllLines($_file)) {
        if ($_line -match '^group "(.+)"') { $_group = $Matches[1]; continue }
        if ($_group -in 'macOS', 'Dotfiles') { continue }
        if ($_line -match '^shortcut\s+(\S+)\s+"([^"]*)"\s+"(.*)"\s*$') {
            $_name = $Matches[1]; $_what = $Matches[3]
            $_cmd = $Matches[2].Replace('$EZA_OPTS', '--icons --group-directories-first')
            if ($_name -in 'reload', 'psg') { continue }
            $Shortcut[$_name] = $_cmd
            $ShortcutRows += [pscustomobject]@{ Group = $_group; Name = $_name; Command = $_cmd; What = $_what }
        }
    }
}
function Expand-MacShortcut {
    $line = $null; $cursor = 0
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    if ($line.Substring(0, $cursor) -match '(?:^|[;|&({])\s*([A-Za-z]+)$') {
        $word = $Matches[1]
        if ($Shortcut.Contains($word)) {
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace($cursor - $word.Length, $word.Length, $Shortcut[$word])
        }
    }
}
Set-PSReadLineKeyHandler -Key Spacebar -ScriptBlock { Expand-MacShortcut; [Microsoft.PowerShell.PSConsoleReadLine]::Insert(' ') }
Set-PSReadLineKeyHandler -Key Enter    -ScriptBlock { Expand-MacShortcut; [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine() }
function cheat { param($Word) $ShortcutRows | Where-Object { -not $Word -or "$($_.Group) $($_.Name) $($_.Command) $($_.What)" -like "*$Word*" } | Format-Table Name, Command, What -GroupBy Group }
function reload { . $PROFILE }
function dot    { Set-Location $Dotfiles }
function grt    { Set-Location (git rev-parse --show-toplevel) }
function lg     { lazygit @args }
function sys    { btop @args }
function lt     { param($Level = 2) eza --tree --icons --git-ignore --group-directories-first --level=$Level . }
function mkcd   { param($Name) New-Item -ItemType Directory -Force $Name | Out-Null; Set-Location $Name }
function ...    { Set-Location ..\.. }
function ....   { Set-Location ..\..\.. }
Remove-Variable _file, _group, _line, _name, _what, _cmd -ErrorAction Ignore
