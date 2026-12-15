$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path ([IO.Path]::GetTempPath()) ("dotfiles test " + [Guid]::NewGuid())
$legacy = Join-Path $dir 'WindowsPowerShell/profile.ps1'
$modern = Join-Path $dir 'PowerShell/profile.ps1'
try {
    New-Item -ItemType Directory -Path (Split-Path $legacy) -Force | Out-Null
    [IO.File]::WriteAllText($legacy, '$global:LegacyProfileTest = 1', [Text.Encoding]::Unicode)
    1..2 | ForEach-Object { & "$root/windows/install-orchestra.ps1" -Documents $dir }
    $env:TERM = 'dumb'
    $env:ORCHESTRA_HOME = $dir
    $env:XAI_API_KEY = 'test-only-value'
    foreach ($file in $legacy,$modern) {
        . $file
        if ($global:DotfilesRoot -ne $root) { throw "Wrong profile root $global:DotfilesRoot" }
        if (!$global:LegacyProfileTest) { throw 'Lost old settings' }
        if ((ai token) -match 'test-only-value' -or (ai token) -notcontains 'XAI_API_KEY set') { throw 'Token check failed' }
        Push-Location
        try {
            orchestra
            if ($PWD.Path -ne $dir) { throw 'Wrong folder' }
            reload
            dot
            if ($PWD.Path -ne $root) { throw 'Wrong dotfiles folder' }
        } finally { Pop-Location }
    }
    if ((Get-ChildItem "$legacy.*.bak" | Measure-Object).Count -ne 1) { throw 'Duplicate backup' }
    'PowerShell profile tests passed'
} finally {
    Remove-Item -LiteralPath $dir -Recurse -Force
}
