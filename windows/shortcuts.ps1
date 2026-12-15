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
if (Get-Command eza -ErrorAction SilentlyContinue) {
Remove-Item Alias:ls -Force -ErrorAction Ignore
# PowerShell-style switches (-Force, -Recurse, -Filter ...) go to Get-ChildItem.
function global:ls   { if ($args | Where-Object { $_ -cmatch '^-[A-Z]' }) { Get-ChildItem @args } elseif ($args) { eza --icons --group-directories-first @args } else { eza -l --icons --git --time-style=relative --group-directories-first . } }
function global:ll   { eza -l --icons --git --group-directories-first @args }
function global:la   { eza -la --icons --git --group-directories-first @args }
function global:tree { eza --tree --icons --level=2 @args }

}

# ── Handy mac-like commands ─────────────────────────────
function global:open  { param($p='.') Invoke-Item $p }
function global:touch { param($f) if (Test-Path $f) { (Get-Item $f).LastWriteTime = Get-Date } else { New-Item $f -ItemType File | Out-Null } }
function global:which { param($c) (Get-Command $c).Source }
function global:..    { Set-Location .. }

# ── The Mac's shortcuts (read from ~/dotfiles, so they stay in step) ─────
# `gs` + Space becomes `git status -sb`. `cheat` or `cheat git` lists them.
$global:Shortcut = [ordered]@{}; $global:ShortcutRows = @()
$_file = "$global:DotfilesRoot\zsh\conf.d\20-shortcuts.zsh"
if (Test-Path $_file) {
    $_group = ''
    foreach ($_line in [IO.File]::ReadAllLines($_file)) {
        if ($_line -match '^group "(.+)"') { $_group = $Matches[1]; continue }
        if ($_group -in 'macOS', 'Dotfiles') { continue }
        if ($_line -match '^shortcut\s+(\S+)\s+"([^"]*)"\s+"(.*)"\s*$') {
            $_name = $Matches[1]; $_what = $Matches[3]
            $_cmd = $Matches[2].Replace('$EZA_OPTS', '--icons --group-directories-first')
            if ($_name -in 'reload', 'psg' -or ($_cmd -like 'eza *' -and !(Get-Command eza -ErrorAction SilentlyContinue))) { continue }
            # Never shadow a real PowerShell alias, cmdlet or program (gm, gl, gp, gcm, gcb, ni ...).
            if (Get-Command $_name -CommandType Alias, Cmdlet, Application -ErrorAction SilentlyContinue) { continue }
            $global:Shortcut[$_name] = $_cmd
            $global:ShortcutRows += [pscustomobject]@{ Group = $_group; Name = $_name; Command = $_cmd; What = $_what }
        }
    }
}
function global:Expand-MacShortcut {
    $line = $null; $cursor = 0
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    if ($line.Substring(0, $cursor) -match '(?:^|[;|&({])\s*([A-Za-z]+)$') {
        $word = $Matches[1]
        if ($global:Shortcut.Contains($word)) {
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace($cursor - $word.Length, $word.Length, $global:Shortcut[$word])
        }
    }
}
Set-PSReadLineKeyHandler -Key Spacebar -ScriptBlock { Expand-MacShortcut; [Microsoft.PowerShell.PSConsoleReadLine]::Insert(' ') }
Set-PSReadLineKeyHandler -Key Enter    -ScriptBlock { Expand-MacShortcut; [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine() }
function global:grt    { Set-Location (git rev-parse --show-toplevel) }
function global:lg     { lazygit @args }
function global:sys    { btop @args }
function global:lt     { param($Level = 2) eza --tree --icons --git-ignore --group-directories-first --level=$Level . }
function global:mkcd   { param($Name) New-Item -ItemType Directory -Force $Name | Out-Null; Set-Location $Name }
function global:...    { Set-Location ..\.. }
function global:....   { Set-Location ..\..\.. }
Remove-Variable _file, _group, _line, _name, _what, _cmd -ErrorAction Ignore
