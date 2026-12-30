# The internet address: a free Cloudflare quick tunnel to the backend on this PC.
# While it is on, anyone who knows the address can reach the backend. It gets a new address at every start.
#
#   powershell -ExecutionPolicy Bypass -File scripts\tunnel.ps1 start
#   powershell -ExecutionPolicy Bypass -File scripts\tunnel.ps1 stop
#   powershell -ExecutionPolicy Bypass -File scripts\tunnel.ps1 address

param([ValidateSet('start', 'stop', 'address')][string]$Action = 'address')
. "$PSScriptRoot\common.ps1"

$exe = Join-Path $Tools 'cloudflared\cloudflared.exe'
$log = Join-Path $Logs 'tunnel.log'
$settings = Read-Settings
$port = if ($settings.PORT) { $settings.PORT } else { 3000 }

# cloudflared writes its address into its log. Nothing if the tunnel is off.
function Get-TunnelAddress {
  if (-not (Get-Started 'tunnel') -or -not (Test-Path $log)) { return $null }
  $stream = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite')
  try { $text = (New-Object IO.StreamReader $stream).ReadToEnd() } finally { $stream.Dispose() }
  if ($text -match 'Registered tunnel connection' -and $text -match 'https://(?!api\.)[a-z0-9-]+\.trycloudflare\.com') { $Matches[0] }
}

# Asks Cloudflare's own name servers. Any other name server that is asked too early
# remembers for a while that the address does not exist.
function Test-Published([string]$Address) {
  $servers = (Resolve-DnsName 'trycloudflare.com' -Type NS -DnsOnly -ErrorAction SilentlyContinue).NameHost
  foreach ($server in $servers) {
    $found = Resolve-DnsName ([Uri]$Address).Host -Server $server -Type A -DnsOnly -ErrorAction SilentlyContinue
    if ($found) { return $true }
  }
  return $false
}

function Test-Address([string]$Address) {
  try { (Invoke-RestMethod "$Address/health" -TimeoutSec 10).app -eq 'carp' } catch { $false }
}

# Waits until [$Condition] is true. Returns false when it takes too long or cloudflared has ended.
function Wait-Until([scriptblock]$Condition, [int]$Seconds) {
  $giveUp = (Get-Date).AddSeconds($Seconds)
  while (-not (& $Condition)) {
    if ((Get-Date) -gt $giveUp -or -not (Get-Started 'tunnel')) { return $false }
    Start-Sleep 2
  }
  return $true
}

function Start-Tunnel {
  if (-not (Test-Path $exe)) { throw "The tunnel program is missing. Expected it in $exe." }
  Say 'Internet: getting an address from Cloudflare...'
  Start-Hidden 'tunnel' $exe "tunnel --no-autoupdate --url http://127.0.0.1:$port" $Run | Out-Null
  $problem =
    if (-not (Wait-Until { Get-TunnelAddress } 40)) { 'No connection to Cloudflare. Is this PC online?' }
    elseif (-not (Wait-Until { Test-Published (Get-TunnelAddress) } 60)) { 'Cloudflare gave out an address, but did not switch it on. The problem is on their side, so try again later.' }
    elseif (-not (Wait-Until { Test-Address (Get-TunnelAddress) } 40)) { 'The address exists, but Carp does not answer there. Try again in a minute.' }
  if ($problem) {
    Stop-Started 'tunnel' | Out-Null
    throw "$problem Details: $log"
  }
  Good 'Internet: on.'
}

switch ($Action) {
  'start'   { if (Get-TunnelAddress) { Say 'Internet: already on.' } else { Stop-Started 'tunnel' | Out-Null; Start-Tunnel } }
  'stop'    { if (Stop-Started 'tunnel') { Good 'Internet: off.' } else { Say 'Internet: was not on.' } }
  'address' { Get-TunnelAddress }
}
