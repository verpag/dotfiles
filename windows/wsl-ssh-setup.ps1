[CmdletBinding()]
param([string]$Distro = 'Ubuntu', [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
# The ssh layer the Mac reaches COLORS through: an ssh server inside WSL, a
# port proxy from Windows port 2222 to it, a firewall rule, and a sign-in task
# that renews the proxy whenever WSL comes back with a new address.
# Run it in an administrator PowerShell; -CheckOnly only reports, from any window.

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (!$CheckOnly -and !$admin) { throw 'Run as administrator, or use -CheckOnly.' }
$distros = ((& wsl.exe -l -v) 2>$null) -replace "`0", ''
if (!(($distros -join "`n") -match [regex]::Escape($Distro))) { throw "WSL distro '$Distro' not found." }

function Get-State {
    # /usr/sbin is not in the PATH wsl -e builds, so call service by its full path.
    $running = ((& wsl.exe -d $Distro -e /usr/sbin/service ssh status) 2>$null) -replace "`0", ''
    $proxy = (& netsh.exe interface portproxy dump) | Select-String 'listenport=2222 '
    $rule = Get-NetFirewallRule -DisplayName 'WSL SSH 2222' -ErrorAction SilentlyContinue
    $task = Get-ScheduledTask -TaskName 'WSL SSH forward' -ErrorAction SilentlyContinue
    [pscustomobject]@{
        SshRunning = "$running" -match 'running'
        PortProxy  = [bool]$proxy
        # Windows stores 100.64.0.0/10 as 100.64.0.0/255.192.0.0.
        Firewall   = [bool]$rule -and (@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) |
            Where-Object { $_ -in '100.64.0.0/10', '100.64.0.0/255.192.0.0' })
        SigninTask = [bool]$task
    }
}

if ($CheckOnly) {
    $state = Get-State
    foreach ($item in $state.PSObject.Properties) {
        Write-Output ('{0,-12} {1}' -f $item.Name, $(if ($item.Value) { 'OK' } else { 'MISSING' }))
    }
    if (!$state.SshRunning -or !$state.PortProxy -or !$state.Firewall -or !$state.SigninTask) { exit 1 }
    return
}

# Inside the distro: install the ssh server and start it at every WSL start.
$ubuntu = @'
set -e
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
apt-get update -y
apt-get install -y openssh-server
if ! grep -qE '^[[:space:]]*command[[:space:]]*=[[:space:]]*service ssh start' /etc/wsl.conf 2>/dev/null; then
    if grep -qE '^[[:space:]]*command[[:space:]]*=' /etc/wsl.conf 2>/dev/null; then
        echo 'Another boot command is already set in /etc/wsl.conf. Add "service ssh start" to it by hand.' >&2
    elif grep -qE '^\[boot\]' /etc/wsl.conf 2>/dev/null; then
        awk '{ print } /^\[boot\]/ && !done { print "command = service ssh start"; done = 1 }' /etc/wsl.conf > /etc/wsl.conf.new
        mv /etc/wsl.conf.new /etc/wsl.conf
    else
        printf '\n[boot]\ncommand = service ssh start\n' >> /etc/wsl.conf
    fi
fi
service ssh start || true
'@
# On Windows: forward port 2222 to the distro. Its address changes on every
# WSL restart, so the sign-in task below runs this again at every sign-in.
$forward = @'
& wsl.exe -d __DISTRO__ -u root -e /usr/sbin/service ssh start 2>$null | Out-Null
$ip = (((& wsl.exe -d __DISTRO__ hostname -I) 2>$null) -replace "`0", '').Trim().Split(' ')[0]
if (-not $ip) { exit 1 }
& netsh.exe interface portproxy delete v4tov4 listenport=2222 listenaddress=0.0.0.0 2>$null | Out-Null
& netsh.exe interface portproxy add v4tov4 listenport=2222 listenaddress=0.0.0.0 connectport=22 connectaddress=$ip
'@

$utf8 = New-Object System.Text.UTF8Encoding $false
$ubuntuFile = Join-Path $env:USERPROFILE 'wsl-ssh-ubuntu.sh'
$forwardFile = Join-Path $env:USERPROFILE 'wsl-ssh-forward.ps1'
[IO.File]::WriteAllText($ubuntuFile, ($ubuntu -replace "`r`n", "`n") + "`n", $utf8)
[IO.File]::WriteAllText($forwardFile, (($forward -replace '__DISTRO__', $Distro) -replace "`r`n", "`n") + "`n", $utf8)
$ubuntuPath = '/mnt/' + $ubuntuFile.Substring(0, 1).ToLower() + ($ubuntuFile.Substring(2) -replace '\\', '/')

& wsl.exe -d $Distro -u root -e bash $ubuntuPath
if ($LASTEXITCODE) { throw "Setting up the ssh server inside $Distro failed." }
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $forwardFile
if ($LASTEXITCODE) { throw 'Creating the port proxy failed.' }

$rule = Get-NetFirewallRule -DisplayName 'WSL SSH 2222' -ErrorAction SilentlyContinue
if ($rule) {
    # Tailscale traffic arrives through its own adapter, not as a local subnet.
    Set-NetFirewallRule -Name $rule.Name -RemoteAddress LocalSubnet,100.64.0.0/10
} else {
    New-NetFirewallRule -DisplayName 'WSL SSH 2222' -Direction Inbound -LocalPort 2222 -Protocol TCP -Action Allow -RemoteAddress LocalSubnet,100.64.0.0/10 | Out-Null
}
& schtasks.exe /Create /TN 'WSL SSH forward' /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$forwardFile`"" /SC ONLOGON /RL HIGHEST /F | Out-Null

Write-Output 'Done. The Ubuntu ssh server is reachable on port 2222.'
Write-Output 'IPv4 addresses of this PC (the Tailscale one is the 100.x address):'
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    ForEach-Object { '   {0,-16} {1}' -f $_.IPAddress, $_.InterfaceAlias }
Write-Output ("Linux user to log in as: {0}" -f (((& wsl.exe -d $Distro -e whoami) 2>$null) -replace "`0", ''))
