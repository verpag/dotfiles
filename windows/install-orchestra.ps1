[CmdletBinding()]
param([string]$Documents = [Environment]::GetFolderPath('MyDocuments'))
$ErrorActionPreference = 'Stop'
if (!$Documents) { throw 'Cannot locate Documents' }
$sourceFile = Join-Path $PSScriptRoot 'profile.ps1'
$escaped = $sourceFile.Replace("'", "''")
$loader = "if (Test-Path -LiteralPath '$escaped') { . '$escaped' } # dotfiles-profile"
foreach ($shell in 'WindowsPowerShell', 'PowerShell') {
    $directory = Join-Path $Documents $shell
    $target = Join-Path $directory 'profile.ps1'
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
    if (!(Test-Path -LiteralPath $target)) {
        try {
            New-Item -ItemType SymbolicLink -Path $target -Target $sourceFile -ErrorAction Stop | Out-Null
        } catch {
            if (Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue) { throw }
            [IO.File]::WriteAllText($target, "$loader`r`n", [Text.UTF8Encoding]::new($true))
        }
    } else {
        $item = Get-Item -LiteralPath $target -Force
        if ($item.LinkType) {
            if ($item.Target -contains $sourceFile) { continue }
            throw "Existing link left untouched: $target"
        }
        $reader = [IO.StreamReader]::new($target, [Text.Encoding]::Default, $true)
        try {
            $contents = $reader.ReadToEnd()
            $encoding = $reader.CurrentEncoding
        } finally { $reader.Dispose() }
        if ($contents.Contains($loader)) { continue }
        if ($contents.Contains('# dotfiles-profile')) { throw "Check previous dotfiles path in $target" }
        Copy-Item -LiteralPath $target -Destination "$target.$([Guid]::NewGuid()).bak"
        $prefix = if ($contents -and !$contents.EndsWith("`n")) { "`r`n" } else { '' }
        [IO.File]::AppendAllText($target, "$prefix$loader`r`n", $encoding)
    }
    Write-Output "Updated $target"
}
