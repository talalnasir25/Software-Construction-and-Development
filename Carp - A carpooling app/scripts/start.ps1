# Starts everything the app needs. Running it twice does no harm.

. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

Set-MissingSecret 'ADMIN_PASSWORD' (New-Password)
$settings = Read-Settings
$port = if ($settings.PORT) { [int]$settings.PORT } else { 3000 }

function Get-Health {
  try { Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 5 } catch { $null }
}

# 1. Database
& "$PSScriptRoot\db.ps1" start

# 2. AI. Everything else works without it.
$hasAi = $settings.AI_PROVIDER -ne 'off'
if ($hasAi) {
  try { & "$PSScriptRoot\ai.ps1" start } catch { $hasAi = $false; Warn "AI: $_" }
} else {
  Say 'AI: switched off in backend\.env.'
}

# 3. Backend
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

# 4. The address for the phone
$address = Get-HomeAddress
Say ''
Good "Carp is ready. It knows $($health.places) places."
if ($address) { Say "Phone on the same Wi-Fi:  http://${address}:$port" }
Say "On this PC:               http://localhost:$port"
Say ''

# 5. The backend loads the AI model in the background. The app can be used in the meantime.
if (-not $hasAi) {
  Warn 'Booking by chat is off. Booking with the form works.'
} else {
  if (-not $health.chat) {
    Say 'AI: loading the model. After switching on the PC this takes about 2 minutes...'
    $giveUp = (Get-Date).AddMinutes(4)
    while (-not (Get-Health).chat -and (Get-Date) -lt $giveUp) { Start-Sleep 2 }
  }
  if ((Get-Health).chat) { Good 'AI: ready. Booking by chat works.' }
  else { Warn "AI: not ready yet. Booking with the form works. Details: $Logs\backend.log and ai.log" }
}
Say ''
Say 'You can close this window, everything keeps running. Use stop.cmd to stop it.'
