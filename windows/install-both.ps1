# Run from the permanent dotfiles checkout in Windows.
[CmdletBinding()]
param([string]$Distribution)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$wslArgs = @()
if ($Distribution) { $wslArgs += @('--distribution', $Distribution) }
$linuxRoot = wsl.exe @wslArgs --exec wslpath -u $root
if ($LASTEXITCODE -ne 0 -or !$linuxRoot) { throw 'Cannot resolve dotfiles in WSL.' }
wsl.exe @wslArgs --exec zsh --version
if ($LASTEXITCODE -ne 0) { throw 'Install zsh in WSL first.' }
wsl.exe @wslArgs --exec bash "$linuxRoot/install.sh" --no-brew
if ($LASTEXITCODE -ne 0) { throw 'WSL installation failed.' }
& "$PSScriptRoot/install-orchestra.ps1"
Write-Output 'Reopen PowerShell and start zsh in WSL. Run ai status in each.'
