# The AI on this PC (Ollama). The program, the model and its settings all stay in the tools folder.
#
#   powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 start
#   powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 stop
#   powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 status
#   powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 download     gets the model named in backend\.env

param(
  [ValidateSet('start', 'stop', 'status', 'download')][string]$Action = 'status',
  [string]$Model
)
. "$PSScriptRoot\common.ps1"

$exe    = Join-Path $Tools 'ollama\ollama.exe'
$aiHome = Join-Path $Tools 'ollama-home'
$url    = 'http://127.0.0.1:11434'
if (-not $Model) { $Model = (Read-Settings).AI_MODEL }

$env:OLLAMA_HOST = '127.0.0.1:11434'              # only this PC can reach it
$env:OLLAMA_MODELS = Join-Path $Tools 'ollama-models'
$env:OLLAMA_NO_CLOUD = '1'                        # chats never leave this PC
$env:OLLAMA_CONTEXT_LENGTH = '8192'               # these four keep the model inside 8 GB of graphics memory
$env:OLLAMA_FLASH_ATTENTION = '1'
$env:OLLAMA_KV_CACHE_TYPE = 'q8_0'
$env:OLLAMA_NUM_PARALLEL = '1'
$env:OLLAMA_MAX_LOADED_MODELS = '1'
$env:OLLAMA_KEEP_ALIVE = '-1'                     # stays loaded until stop.cmd, so answers are quick
$env:LLAMA_ARG_CACHE_RAM = '512'                  # MB of normal memory for old prompts, instead of up to 8 GB

function Test-Ai { try { (Invoke-RestMethod "$url/api/version" -TimeoutSec 3).version } catch { $null } }

function Start-Ai {
  if (Test-Ai) { Say 'AI: already running.'; return }
  if (-not (Test-Path $exe)) { throw "Ollama is missing. Expected it in $exe." }
  New-Item -ItemType Directory -Force $aiHome | Out-Null
  $process = Start-Hidden 'ai' $exe 'serve' $aiHome
  $giveUp = (Get-Date).AddSeconds(30)
  while (-not (Test-Ai)) {
    if ($process.HasExited -or (Get-Date) -gt $giveUp) { throw "The AI did not start. See $Logs\ai.log." }
    Start-Sleep -Milliseconds 300
  }
  Good 'AI: started.'
}

# Ollama's own small files would go to C: otherwise. Only for Ollama, so it is set back at the end.
$userFolder = $env:USERPROFILE
$env:USERPROFILE = $aiHome
try {
  switch ($Action) {
    'start' {
      Start-Ai
      if ((Invoke-RestMethod "$url/api/tags").models.name -notcontains $Model) {
        throw "The model $Model is missing. Download it with: powershell -ExecutionPolicy Bypass -File scripts\ai.ps1 download"
      }
    }
    'stop'     { if (Stop-Started 'ai') { Good 'AI: stopped.' } else { Say 'AI: was not running.' } }
    'status'   { if (Test-Ai) { Good 'AI: running.'; & $exe list } else { Say 'AI: not running.' } }
    'download' {
      Start-Ai
      Say "Downloading $Model..."
      # Asking the server directly shows no progress bar, which keeps the log short.
      $body = @{ model = $Model; stream = $false } | ConvertTo-Json
      $result = Invoke-RestMethod "$url/api/pull" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 14400
      if ($result.status -ne 'success') { throw "The download failed: $($result.status)" }
      Good "The model $Model is ready."
    }
  }
} finally {
  $env:USERPROFILE = $userFolder
}
