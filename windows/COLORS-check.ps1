[CmdletBinding()]
param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$envFile = "$HOME\dotfiles\windows\profile.ps1"
if (!(Test-Path -LiteralPath $envFile)) { throw "Profile missing: $envFile" }
. $envFile
Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (!$CheckOnly -and $admin) { throw 'Open a normal PowerShell window without Run as administrator.' }
if (!$CheckOnly -and !(Get-Command grok -CommandType Application -ErrorAction SilentlyContinue)) {
    if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
        winget.exe install --id xAI.GrokBuild --exact --source winget
        if ($LASTEXITCODE) { Write-Warning 'Grok install returned a nonzero code. Check Windows output.' }
        foreach ($dir in "$HOME\.grok\bin","$env:LOCALAPPDATA\Microsoft\WinGet\Links") {
            if ((Test-Path -LiteralPath $dir) -and ($env:Path -split ';') -notcontains $dir) { $env:Path += ";$dir" }
        }
    } else { Write-Warning 'WinGet missing.' }
}
Write-Output '=== Windows ==='
try { ai status } catch { Write-Warning 'Windows status check failed. Continuing to Ubuntu.' }
if (Get-Command grok -CommandType Application -ErrorAction SilentlyContinue) { grok --version }
$ubuntuHome = wsl.exe -d Ubuntu --exec printenv HOME
if ($LASTEXITCODE -or $ubuntuHome -ne '/home/btok') { throw 'Unexpected Ubuntu home. No WSL changes.' }
foreach ($tool in 'codex','gemini') {
    $found = wsl.exe -d Ubuntu --exec zsh -lic "whence -p $tool"
    if ($found -and $found -notmatch '^/mnt/[a-z]/') { continue }
    if ($CheckOnly) { continue }
    $packageName = if ($tool -eq 'codex') { '@openai/codex@0.177.4' } else { '@google/gemini-cli@0.73.0' }
    Write-Output "Installing $packageName for Ubuntu"
    wsl.exe -d Ubuntu --cd $ubuntuHome --exec env PATH=/usr/bin:/bin /usr/bin/npm install --global --prefix "$ubuntuHome/.local" $packageName
    if ($LASTEXITCODE) { Write-Warning "Ubuntu install failed for $tool" }
}
Write-Output '=== Ubuntu ==='
wsl.exe -d Ubuntu --exec zsh -lic 'ai status; for tool in codex gemini; do case $(whence -p $tool) in /mnt/*) echo $tool-Windows-path;; /*) $tool --version;; *) echo $tool-missing;; esac; done; readlink ~/.zshrc'
if ($LASTEXITCODE) { throw 'WSL verification failed.' }
