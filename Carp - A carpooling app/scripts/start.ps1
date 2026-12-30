# Starts everything the app needs. Running it twice does no harm.

. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

$settings = Read-Settings
$port = if ($settings.PORT) { [int]$settings.PORT } else { 3000 }

function Get-Health {
  try { Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 5 } catch { $null }
}

# 1. Database
& "$PSScriptRoot\db.ps1" start

# 2. Backend
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { throw 'Node.js is missing. Install version 24 or newer from https://nodejs.org' }
if (-not (Test-Path "$Backend\node_modules")) {
  Say 'First start: installing the backend packages...'
  $env:npm_config_cache = Join-Path $Tools 'npm-cache'
  Push-Location $Backend
  npm ci --no-audit --no-fund
  Pop-Location
  if ($LASTEXITCODE -ne 0) { throw 'Installing the backend packages failed.' }
}

if (Get-Started 'backend') {
  Say 'Backend: already running.'
} else {
  if (Test-Port $port) { throw "Another program is already using port $port. Close it, or change PORT in backend\.env." }
  $process = Start-Hidden 'backend' $node 'src/server.ts' $Backend
  $giveUp = (Get-Date).AddSeconds(30)
  while (-not (Get-Health)) {
    if ($process.HasExited -or (Get-Date) -gt $giveUp) { throw "The backend did not start. See $Logs\backend.log" }
    Start-Sleep -Milliseconds 300
  }
  Good "Backend: started on port $port."
}

$health = Get-Health
if (-not $health) { throw "The backend does not answer. Run stop.cmd, then start.cmd again. Details: $Logs\backend.log" }

# 3. The address for the phone
$address = Get-HomeAddress
Say ''
Good "Carp is ready. It knows $($health.places) places."
if ($address) { Say "Phone on the same Wi-Fi:  http://${address}:$port" }
Say "On this PC:               http://localhost:$port"
Say ''
Say 'You can close this window, everything keeps running. Use stop.cmd to stop it.'
