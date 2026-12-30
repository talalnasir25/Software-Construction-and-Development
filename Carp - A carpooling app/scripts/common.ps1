# Paths and small helpers that the other scripts share. Not meant to be run on its own.

$ErrorActionPreference = 'Stop'

$Carp    = Split-Path $PSScriptRoot -Parent                 # this project
$Root    = Split-Path (Split-Path $Carp -Parent) -Parent    # D:\SCD-Mobile-App
$Tools   = Join-Path $Root 'tools'
$Backend = Join-Path $Carp 'backend'
$App     = Join-Path $Carp 'carp_app'
$Logs    = Join-Path $Tools 'logs'
$Run     = Join-Path $Tools 'run'                           # remembers the programs we started
$EnvFile = Join-Path $Backend '.env'
New-Item -ItemType Directory -Force $Logs, $Run | Out-Null

function Say([string]$Text)  { Write-Host $Text }
function Good([string]$Text) { Write-Host $Text -ForegroundColor Green }
function Warn([string]$Text) { Write-Host $Text -ForegroundColor Yellow }

# Reads backend\.env into a table. Creates the file from the example the first time.
function Read-Settings {
  if (-not (Test-Path $EnvFile)) { Copy-Item (Join-Path $Backend '.env.example') $EnvFile }
  $settings = @{}
  foreach ($line in [IO.File]::ReadAllLines($EnvFile)) {
    if ($line -match '^\s*([A-Z_0-9]+)\s*=\s*(.*?)\s*$') { $settings[$Matches[1]] = $Matches[2] }
  }
  $settings
}

function New-Secret {
  $bytes = New-Object byte[] 20
  $random = [Security.Cryptography.RandomNumberGenerator]::Create()
  $random.GetBytes($bytes)
  $random.Dispose()
  -join ($bytes | ForEach-Object { $_.ToString('x2') })
}

# Shorter, for passwords that a person types on a phone. Without letters that look alike.
function New-Password {
  $letters = 'abcdefghjkmnpqrstuvwxyz23456789'
  $bytes = New-Object byte[] 12
  $random = [Security.Cryptography.RandomNumberGenerator]::Create()
  $random.GetBytes($bytes)
  $random.Dispose()
  -join ($bytes | ForEach-Object { $letters[$_ % $letters.Length] })
}

# Writes a random password into backend\.env if that line is still empty. Never prints it.
function Set-MissingSecret([string]$Name, [string]$Secret = (New-Secret)) {
  if ((Read-Settings)[$Name]) { return }
  $text = [IO.File]::ReadAllText($EnvFile)
  $line = "$Name=$Secret"
  if ($text -match "(?m)^$Name=") {
    $text = $text -replace "(?m)^$Name=[^\r\n]*", $line
  } else {
    $text = $text.TrimEnd() + "`r`n$line`r`n"
  }
  [IO.File]::WriteAllText($EnvFile, $text)
}

function Test-Port([int]$Port) {
  $client = New-Object Net.Sockets.TcpClient
  try { $client.Connect('127.0.0.1', $Port); $true } catch { $false } finally { $client.Dispose() }
}

# Runs a program in a hidden window of its own, so it keeps running after this window
# closes. Its messages go to tools\logs, and its id is remembered for stop.cmd.
function Start-Hidden([string]$Name, [string]$Exe, [string]$Arguments, [string]$Folder) {
  $log = Join-Path $Logs "$Name.log"
  if (Test-Path $log) { Move-Item $log (Join-Path $Logs "$Name.previous.log") -Force }
  $command = "/s /c `"`"$Exe`" $Arguments > `"$log`" 2>&1`""
  $process = Start-Process $env:ComSpec $command -WorkingDirectory $Folder -WindowStyle Hidden -PassThru
  "$($process.Id) $($process.StartTime.ToFileTimeUtc())" | Out-File (Join-Path $Run "$Name.pid") -Encoding ascii
  $process
}

# Windows reuses program ids. The start time makes sure that we never stop a program that isn't ours.
function Get-Started([string]$Name) {
  $file = Join-Path $Run "$Name.pid"
  if (-not (Test-Path $file)) { return $null }
  $id, $started = (Get-Content $file -TotalCount 1) -split ' '
  $process = Get-Process -Id $id -ErrorAction SilentlyContinue
  if ($process -and "$($process.StartTime.ToFileTimeUtc())" -eq $started) { return $process }
  Remove-Item $file
  return $null
}

function Stop-Started([string]$Name) {
  $process = Get-Started $Name
  if (-not $process) { return $false }
  taskkill /PID $process.Id /T /F | Out-Null    # /T also stops the program inside the hidden window
  $process.WaitForExit(10000) | Out-Null
  Remove-Item (Join-Path $Run "$Name.pid") -ErrorAction SilentlyContinue
  return $true
}

# This PC's address at home: the network card that has a router behind it.
function Get-HomeAddress {
  foreach ($card in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($card.OperationalStatus -ne 'Up') { continue }
    $ip = $card.GetIPProperties()
    if (-not ($ip.GatewayAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' })) { continue }
    $address = $ip.UnicastAddresses | Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
    if ($address) { return $address.Address.ToString() }
  }
}
