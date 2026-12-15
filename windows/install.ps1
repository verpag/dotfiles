#Requires -Version 7
<#
  Gives Windows the same terminal as the Mac.

    pwsh -ExecutionPolicy Bypass -File windows\install.ps1
    ... -NoPrograms   skip the programs and the font
    ... -NoUbuntu     skip zsh in Ubuntu (WSL)

  Safe to run again. Every settings file is copied to <name>.bak-<date> before it changes,
  and settings this script does not know about are kept.
#>
param([switch]$NoPrograms, [switch]$NoUbuntu, [string]$ProfilePath = $PROFILE.CurrentUserCurrentHost)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$schemes = @(Get-Content "$PSScriptRoot\schemes.json" -Raw | ConvertFrom-Json -AsHashtable)

# Reads JSON with comments and trailing commas, as the editors allow.
function Read-Settings($path) {
    if ((Test-Path $path) -and (Get-Content $path -Raw)) { Get-Content $path -Raw | ConvertFrom-Json -AsHashtable } else { [ordered]@{} }
}
function Save-Settings($path, $settings) {
    $new = $settings | ConvertTo-Json -Depth 50
    if (Test-Path $path) {
        $old = Read-Settings $path | ConvertTo-Json -Depth 50
        if ($old -ceq $new) { "    unchanged  $path"; return }
        Copy-Item $path "$path.bak-$stamp"
    }
    Set-Content $path $new -Encoding utf8
    "    updated    $path"
}

if (-not $NoPrograms) {
    '==> Programs'
    $ids = 'Starship.Starship', 'eza-community.eza', 'sharkdp.bat', 'sharkdp.fd', 'BurntSushi.ripgrep.MSVC', 'junegunn.fzf',
        'ajeetdsouza.zoxide', 'JesseDuffield.lazygit', 'aristocratos.btop4win', 'DEVCOM.JetBrainsMonoNerdFont'
    foreach ($id in $ids) {
        winget list --id $id -e --accept-source-agreements --disable-interactivity *> $null
        if ($LASTEXITCODE -eq 0) { "    present    $id"; continue }
        winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
        if ($LASTEXITCODE -eq 0) { "    installed  $id" } else { Write-Warning "$id was not installed (winget exit code $LASTEXITCODE)" }
    }
}

'==> PowerShell'
$line = ". '$PSScriptRoot\profile.ps1'"
$current = (Test-Path $ProfilePath) ? (Get-Content $ProfilePath -Raw) : ''
if ("$current".Contains($line)) { "    unchanged  $ProfilePath" }
else {
    New-Item -ItemType Directory -Force (Split-Path $ProfilePath) | Out-Null
    if ($current) { Copy-Item $ProfilePath "$ProfilePath.bak-$stamp" }
    Set-Content $ProfilePath ("$line`n$current".TrimEnd()) -Encoding utf8
    "    updated    $ProfilePath"
}

'==> Windows Terminal'
$terminal = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if (-not (Test-Path (Split-Path $terminal))) { '    not installed, skipped' }
else {
    $s = Read-Settings $terminal
    $s['schemes'] = @(@($s['schemes']) | Where-Object { $_ -and $_.name -notin $schemes.name }) + $schemes
    if (-not $s['profiles']) { $s['profiles'] = [ordered]@{} }
    if (-not $s.profiles['defaults']) { $s.profiles['defaults'] = [ordered]@{} }
    $d = $s.profiles.defaults
    $d['colorScheme'] = 'Catppuccin Mocha'; $d['opacity'] = 100; $d['useAcrylic'] = $false; $d['historySize'] = 10000
    $d['font'] = [ordered]@{ face = 'JetBrainsMono NF'; size = 12 }   # looks like 15 pt on the Mac
    $ubuntuHome = wsl.exe -d Ubuntu --exec printenv HOME 2>$null
    $ubuntuHomeUnc = if (-not $LASTEXITCODE -and $ubuntuHome -match '^/') { '\\wsl.localhost\Ubuntu' + ($ubuntuHome.Trim() -replace '/', '\') }
    $mine = @(
        @('{77824a48-c3de-4e79-9014-cfc99fb57676}', 'Main', 'Catppuccin Mocha'),
        @('{5d1c1f0e-6f0b-4c55-9f5e-0a3a6b7c1d02}', 'Tokyo Night', 'Tokyo Night'),
        @('{5d1c1f0e-6f0b-4c55-9f5e-0a3a6b7c1d03}', 'Dracula', 'Dracula')
    ) | ForEach-Object {
        # No --cd ~: it overrode the folder from Explorer's "Open in Terminal". The Ubuntu home is the start folder instead.
        $p = [ordered]@{ guid = $_[0]; name = $_[1]; colorScheme = $_[2]; commandline = 'wsl.exe -d Ubuntu'; hidden = $false }
        if ($ubuntuHomeUnc) { $p['startingDirectory'] = $ubuntuHomeUnc }
        $p
    }
    $s.profiles['list'] = @($mine) + @(@($s.profiles['list']) | Where-Object { $_ -and $_.guid -notin $mine.guid })
    $s['defaultProfile'] = $mine[0].guid

    # iTerm2's keys, with Ctrl+Shift in place of Command
    $keys = @(
        @('splitRight', 'ctrl+shift+d', [ordered]@{ action = 'splitPane'; split = 'right'; splitMode = 'duplicate' }),
        @('splitDown', 'ctrl+alt+shift+d', [ordered]@{ action = 'splitPane'; split = 'down'; splitMode = 'duplicate' }),
        @('paneLeft', 'ctrl+shift+left', [ordered]@{ action = 'moveFocus'; direction = 'left' }),
        @('paneRight', 'ctrl+shift+right', [ordered]@{ action = 'moveFocus'; direction = 'right' }),
        @('zoom', 'ctrl+shift+.', 'togglePaneZoom'),
        @('clear', 'ctrl+shift+k', [ordered]@{ action = 'clearBuffer'; clear = 'all' }),
        @('broadcast', 'ctrl+alt+i', 'toggleBroadcastInput')
    )
    $free = 'alt+left', 'alt+right'   # the shell uses these to move by word
    $s['actions'] = @(@($s['actions']) | Where-Object { $_ -and $_['id'] -notlike 'User.mac.*' }) +
        @($keys | ForEach-Object { [ordered]@{ command = $_[2]; id = "User.mac.$($_[0])" } })
    $s['keybindings'] = @(@($s['keybindings']) | Where-Object { $_ -and $_['keys'] -notin (@($keys | ForEach-Object { $_[1] }) + $free) }) +
        @($keys | ForEach-Object { [ordered]@{ id = "User.mac.$($_[0])"; keys = $_[1] } }) +
        @($free | ForEach-Object { [ordered]@{ id = $null; keys = $_ } })
    Save-Settings $terminal $s
}

'==> VS Code and Cursor'
$c = $schemes | Where-Object name -eq 'Catppuccin Mocha'
$colors = [ordered]@{
    'terminal.background' = $c.background; 'terminal.foreground' = $c.foreground
    'terminalCursor.foreground' = $c.cursorColor; 'terminal.selectionBackground' = $c.selectionBackground
}
foreach ($n in 'Black', 'Red', 'Green', 'Yellow', 'Blue', 'Purple', 'Cyan', 'White') {
    $v = $n -eq 'Purple' ? 'Magenta' : $n
    $colors["terminal.ansi$v"] = $c[$n.ToLower()]; $colors["terminal.ansiBright$v"] = $c["bright$n"]
}
foreach ($app in 'Code', 'Cursor') {
    $file = "$env:APPDATA\$app\User\settings.json"
    if (-not (Test-Path (Split-Path $file))) { "    $app is not installed, skipped"; continue }
    $s = Read-Settings $file
    if (-not $s['terminal.integrated.profiles.windows']) { $s['terminal.integrated.profiles.windows'] = [ordered]@{} }
    $s['terminal.integrated.profiles.windows']['Main'] = [ordered]@{
        path = 'C:\Windows\System32\wsl.exe'; args = @('-d', 'Ubuntu')
        env = [ordered]@{ DOTFILES_ICONS = '1'; WSLENV = 'DOTFILES_ICONS' }; icon = 'terminal-linux'
    }
    $s['terminal.integrated.defaultProfile.windows'] = 'Main'
    # Tasks keep running in PowerShell.
    if (-not $s['terminal.integrated.automationProfile.windows']) {
        $s['terminal.integrated.automationProfile.windows'] = [ordered]@{ path = 'C:\Program Files\PowerShell\7\pwsh.exe' }
    }
    $s['terminal.integrated.fontFamily'] = "'JetBrainsMono NF', 'JetBrainsMono Nerd Font', monospace"
    if (-not $s['terminal.integrated.fontSize']) { $s['terminal.integrated.fontSize'] = 15 }
    if (-not $s['workbench.colorCustomizations']) { $s['workbench.colorCustomizations'] = [ordered]@{} }
    foreach ($k in $colors.Keys) { $s['workbench.colorCustomizations'][$k] = $colors[$k] }
    Save-Settings $file $s
}

if (-not $NoUbuntu) {
    '==> Ubuntu (WSL)'
    $script = (wsl.exe -d Ubuntu -- wslpath -a ($PSScriptRoot.Replace('\', '/') + '/setup-ubuntu.sh'))
    if ($LASTEXITCODE -eq 0 -and $script) { wsl.exe -d Ubuntu -- bash "$script" }
    else { Write-Warning 'Ubuntu was not found. Install it with "wsl --install -d Ubuntu", then run this script again.' }
}
'==> Done. Close Windows Terminal completely and open it again.'
