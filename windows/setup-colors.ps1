[CmdletBinding()]
param([string]$Root = "$HOME\dotfiles", [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
# The old one-time copy of profile.ps1 and zshrc (pinned by hash) is gone: git keeps them current now.
if (!(Test-Path -LiteralPath (Join-Path $Root 'windows/profile.ps1'))) { throw "Dotfiles missing: $Root" }
if ($CheckOnly) { Write-Output 'Validated.'; return }
Set-Location -LiteralPath $HOME
foreach ($tool in 'codex','gemini') {
    if (!(Get-Command $tool -ErrorAction SilentlyContinue)) {
        $pkg = if ($tool -eq 'codex') { '@openai/codex' } else { '@google/gemini-cli' }
        & npm.cmd install --global --prefix "$env:APPDATA\npm" $pkg
        if ($LASTEXITCODE) { Write-Warning "Check $tool install" }
    }
}
if (!(Get-Command grok -ErrorAction SilentlyContinue)) {
    if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Warning 'Run Grok setup in non-elevated PowerShell.'
    } elseif (Get-Command winget.exe -ErrorAction SilentlyContinue) {
        winget.exe install --id xAI.GrokBuild --exact --source winget
        if ($LASTEXITCODE) { Write-Warning 'Check Grok in a new PowerShell window.' }
    } else { Write-Warning 'WinGet missing. Grok skipped.' }
}
$mode = 'native'
$entry = "$env:ProgramFiles\ZCode\resources\glm\zcode.cjs"
if (Test-Path -LiteralPath $entry) {
    $version = & node.exe $entry --version
    if ($LASTEXITCODE -eq 0 -and "$version" -match '\d+\.\d+\.\d+') {
        [IO.File]::WriteAllText((Join-Path $Root 'windows/zcode-entry.txt'), $entry)
        $mode = 'bridge'
    }
}
. (Join-Path $Root 'windows/profile.ps1')
Write-Output '=== Windows ==='
foreach ($tool in 'codex','gemini','grok','starship') {
    if (Get-Command $tool -ErrorAction SilentlyContinue) { & $tool --version }
}
if ($mode -eq 'bridge') { zcode --version }
ai status
Write-Output '=== Ubuntu ==='
$scriptPath = wsl.exe -d Ubuntu --exec wslpath -u (Join-Path $PSScriptRoot 'setup-wsl.sh')
if ($LASTEXITCODE -or !$scriptPath) { throw 'Cannot locate WSL installer.' }
wsl.exe -d Ubuntu --exec bash $scriptPath $mode
if ($LASTEXITCODE) { throw 'Check Ubuntu installation.' }
