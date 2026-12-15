# Loaded in both Windows PowerShell and PowerShell 7. No credentials here.
$dotfilesProfile = Get-Item -LiteralPath $PSCommandPath
$global:DotfilesRoot = if ($dotfilesProfile.LinkType) {
    Split-Path -Parent (Split-Path -Parent (@($dotfilesProfile.Target)[0]))
} else { Split-Path -Parent $PSScriptRoot }
if ($global:ColoursLoadedRoot -eq $global:DotfilesRoot) { return }
$global:ColoursLoadedRoot = $global:DotfilesRoot
if (!$env:EDITOR) { $env:EDITOR = 'notepad.exe' }

foreach ($binDir in @("$env:LOCALAPPDATA\agy\bin", "$HOME\.local\bin", "$HOME\.grok\bin", "$env:LOCALAPPDATA\Microsoft\WinGet\Links", "$env:APPDATA\npm", "$env:ProgramFiles\starship\bin", "$env:ProgramFiles\nodejs")) {
    if ((Test-Path -LiteralPath $binDir) -and ($env:Path -split ';') -notcontains $binDir) {
        $env:Path += ";$binDir"
    }
}
$global:ColoursZCode = Join-Path $global:DotfilesRoot 'windows/zcode-entry.txt'
if (Test-Path -LiteralPath $global:ColoursZCode) {
    function global:zcode {
        $entry = (Get-Content -LiteralPath $global:ColoursZCode -TotalCount 1)
        if ($entry -ne "$env:ProgramFiles\ZCode\resources\glm\zcode.cjs" -or !(Test-Path -LiteralPath $entry)) {
            throw 'Check the ZCode installation.'
        }
        $previous = $env:ZCODE_BUILTIN_PROVIDER_CONFIG_FILE
        try {
            if (!$previous) { $env:ZCODE_BUILTIN_PROVIDER_CONFIG_FILE = "$env:ProgramFiles\ZCode\resources\config\provider\zcode-builtin.json" }
            & node.exe $entry @args
        } finally { $env:ZCODE_BUILTIN_PROVIDER_CONFIG_FILE = $previous }
    }
}

function global:edit { & $env:EDITOR @args }
function global:config {
    param([ValidateSet('shell','zshrc','local','ai','prompt')]$Section = 'shell')
    switch ($Section) {
        local { edit (Join-Path $HOME '.dotfiles.local.ps1') }
        prompt { edit $env:STARSHIP_CONFIG }
        default { edit (Join-Path $global:DotfilesRoot 'windows/profile.ps1') }
    }
}
function global:zshrc { config shell }
function global:zc { config shell }
function global:dot { Set-Location -LiteralPath $global:DotfilesRoot }
function global:reload { $global:ColoursLoadedRoot = $null; . (Join-Path $global:DotfilesRoot 'windows/profile.ps1') }
function global:orchestra {
    if ($args[0] -eq 'check') { ai status; return }
    if ($args.Count) {
        $task = Join-Path $global:DotfilesRoot 'bin/orchestra.py'
        if (Get-Command py -ErrorAction SilentlyContinue) { py -3 $task @args }
        else { python.exe $task @args }
        return
    }
    $folders = if ($env:ORCHESTRA_HOME) { $env:ORCHESTRA_HOME } else { 'C:\AI-Orchestrator'; Join-Path $HOME 'AI-Orchestrator' }
    foreach ($folder in $folders) {
        if (Test-Path -LiteralPath $folder -PathType Container) {
            Set-Location -LiteralPath $folder
            return
        }
    }
    Write-Error 'AI-Orchestrator folder not found.'
}
function global:ai {
    param([ValidateSet('login','status','token')][Parameter(Mandatory)]$Action,
          [ValidateSet('codex','claude','grok','agy','gemini','zcode')]$Name)
    switch ($Action) {
        login {
            switch ($Name) {
                claude { claude auth login }
                gemini { throw 'Personal Google account: ai login agy. For API/enterprise access, run gemini directly.' }
                { $_ -in 'codex','grok','agy','zcode' } { & $Name login }
                default { throw 'ai login codex|claude|grok|agy|zcode' }
            }
        }
        token {
            foreach ($key in 'OPENAI_API_KEY','ANTHROPIC_API_KEY','CLAUDE_CODE_OAUTH_TOKEN','XAI_API_KEY','GEMINI_API_KEY','GOOGLE_API_KEY','ZAI_API_KEY','ZHIPUAI_API_KEY') {
                if ([Environment]::GetEnvironmentVariable($key)) { "$key set" } else { "$key unset" }
            }
        }
        status {
            foreach ($tool in 'codex','claude','grok','agy','gemini','zcode') {
                if ($tool -eq 'zcode' -and (Test-Path -LiteralPath $global:ColoursZCode)) {
                    'zcode  CLI via node.exe (login unverified)'
                    continue
                }
                $cmd = Get-Command $tool -CommandType Application,ExternalScript -ErrorAction SilentlyContinue | Select-Object -First 1
                if (!$cmd) { "$tool  missing"; continue }
                if ($tool -eq 'zcode' -and $cmd.Path -like '*\ZCode\ZCode.exe') {
                    'zcode  desktop only (CLI unverified)'
                    continue
                }
                $state = 'login unverified'
                if ($tool -eq 'gemini') { $state = 'legacy CLI; personal Google login: ai login agy' }
                if ($tool -in 'codex','claude','agy') {
                    # Windows PowerShell 5.1 can turn informational stderr into
                    # a terminating NativeCommandError under Stop. Scope this
                    # preference to the probe and use the process exit code.
                    $signedIn = & {
                        $ErrorActionPreference = 'Continue'
                        $PSNativeCommandUseErrorActionPreference = $false
                        try {
                            if ($tool -eq 'agy') {
                                & $cmd.Path login --status *> $null
                                return ($LASTEXITCODE -eq 0)
                            }
                            if ($tool -eq 'codex') {
                                & $cmd.Path login status *> $null
                                return ($LASTEXITCODE -eq 0)
                            }
                            $data = & $cmd.Path auth status --json 2>$null
                            return ($LASTEXITCODE -eq 0 -and ($data -join '') -match '"loggedIn":\s*true')
                        } catch { return $false }
                    }
                    if ($signedIn -eq $true) { $state = 'signed in' }
                    elseif ($tool -eq 'agy' -and (Test-Path '\\wsl.localhost\Ubuntu\tmp')) {
                        Push-Location -LiteralPath '\\wsl.localhost\Ubuntu\tmp'
                        try {
                            & $cmd.Path login --status *> $null
                            if ($LASTEXITCODE -eq 0) { $state = 'signed in via Ubuntu (WSL)' }
                        } finally { Pop-Location }
                    }
                }
                "$tool  $($cmd.Path) ($state)"
            }
        }
    }
}
function global:cheat {
    param($Word)
    if ($Word -and $Word -ne 'ai' -and $global:ShortcutRows) {
        $global:ShortcutRows | Where-Object { "$($_.Group) $($_.Name) $($_.Command) $($_.What)" -like "*$Word*" } | Format-Table Name, Command, What -GroupBy Group
        return
    }
    if (!$Word -and $global:ShortcutRows) { $global:ShortcutRows | Format-Table Name, Command, What -GroupBy Group }
    'orchestra tutorial | ai status | ai token | ai login NAME | orchestra [kod|konsept|agy] | config [shell|local|ai|prompt] | edit FILE | dot | reload' }

$theme = if ($env:DOTFILES_ICONS -eq '1' -or ($env:WT_SESSION -and $env:DOTFILES_ICONS -ne '0')) { 'starship/starship.toml' } else { 'starship/plain.toml' }
$env:STARSHIP_CONFIG = Join-Path $global:DotfilesRoot $theme
if (Test-Path -LiteralPath (Join-Path $HOME '.dotfiles.local.ps1')) { . (Join-Path $HOME '.dotfiles.local.ps1') }
if ($env:TERM -ne "dumb" -and (Get-Command starship -CommandType Application -ErrorAction SilentlyContinue)) {
    Invoke-Expression (& starship init powershell | Out-String)
}

if ($PSVersionTable.PSVersion.Major -ge 7 -and $env:TERM -ne 'dumb' -and (Get-Module PSReadLine)) {
    . (Join-Path $global:DotfilesRoot 'windows/shortcuts.ps1')
}
