# Starts everything the app needs. Running it twice does no harm.
#
#   start.cmd             for a phone in the same Wi-Fi
#   start.cmd internet    also for a phone anywhere else

param([ValidateSet('', 'internet')][string]$Mode = '')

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

# 2. AI. Everything else works without it. A problem is shown at the end, below the big code.
$noAi = ''
if ($settings.AI_PROVIDER -eq 'off') {
  $noAi = 'It is switched off in backend\.env.'
} else {
  try { & "$PSScriptRoot\ai.ps1" start } catch { $noAi = "$_" }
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

# 4. The internet address, only when asked for. A problem is shown below the big code too.
$noInternet = ''
if ($Mode -eq 'internet') {
  try { & "$PSScriptRoot\tunnel.ps1" start } catch { $noInternet = "$_" }
}

# 5. The addresses for the phone
$wifi = Get-HomeAddress
$atHome = if ($wifi) { "http://${wifi}:$port" }
$anywhere = & "$PSScriptRoot\tunnel.ps1" address
Say ''
Good "Carp is ready. It knows $($health.places) places."
Say "On this PC:               http://localhost:$port"
if ($atHome) { Say "Phone on the same Wi-Fi:  $atHome" }
if ($anywhere) { Say "Phone anywhere else:      $anywhere" }
$best = if ($anywhere) { $anywhere } else { $atHome }
if ($best) {
  Say ''
  Say "Scan this with the phone's camera, then tap ""Open in Carp"" ($best):"
  Say ''
  & $node "$PSScriptRoot\qr.mjs" "$best/connect"
}
Say ''
if ($noInternet) {
  Warn 'Internet: NO ADDRESS. The code above only works in the same Wi-Fi.'
  Warn $noInternet
  Say ''
}

# 6. The backend loads the AI model in the background. The app can be used in the meantime.
if ($noAi) {
  Warn 'AI: booking by chat is off. Booking with the form works.'
  Warn $noAi
} else {
  if (-not $health.chat) {
    Say 'AI: loading the model. After switching on the PC this takes about 2 minutes...'
    $giveUp = (Get-Date).AddMinutes(4)
    while (-not (Get-Health).chat -and (Get-Date) -lt $giveUp) { Start-Sleep 2 }
  }
  if ((Get-Health).chat) { Good 'AI: ready. Booking by chat works.' }
  else { Warn "AI: not ready yet. Booking with the form works. Details: $Logs\backend.log and ai.log" }
}

# 7. What needs the internet and an account of yours
switch ((Get-Health).mail) {
  'ready'  { Good 'Emails: ready.' }
  'off'    { Say 'Emails: off. "Forgot password" works for the demo accounts only. See README.md.' }
  default  { Warn "Emails: not working. Check MAIL_USER and MAIL_PASSWORD in backend\.env. Details: $Logs\backend.log" }
}
switch ((Get-Health).notifications) {
  'ready'  { Good 'Notifications: ready.' }
  'off'    { Say 'Notifications when the app is closed: off. See README.md.' }
  default  { Warn "Notifications: not working. Check the files in backend\firebase. Details: $Logs\backend.log" }
}
Say ''
Say 'You can close this window, everything keeps running. Use stop.cmd to stop it.'
