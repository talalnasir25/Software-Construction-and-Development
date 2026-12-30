# Demo data: made-up riders, drivers, vehicles and rides.
#
#   scripts\demo-data.cmd         deletes all accounts and rides, then fills in fresh demo data (asks first)
#   scripts\demo-data.cmd dump    saves the demo data as backend\db\dump\carp-demo-data.sql

param([ValidateSet('fill', 'dump')][string]$Action = 'fill', [switch]$Yes)
. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

if ($Action -eq 'fill' -and -not $Yes) {
  Warn 'This deletes ALL accounts and rides in Carp and fills in fresh demo data.'
  if ((Read-Host 'Type YES to go on') -ne 'YES') { Say 'Nothing was changed.'; exit 0 }
}

& "$PSScriptRoot\db.ps1" start
Set-MissingSecret 'ADMIN_PASSWORD' (New-Password)
$settings = Read-Settings
$bin = Join-Path $Tools 'postgres\bin'
$env:PGHOST = '127.0.0.1'
$env:PGPORT = $settings.PGPORT
$env:PGUSER = $settings.PGUSER
$env:PGPASSWORD = $settings.PGPASSWORD

function Invoke-Step([string]$What, [scriptblock]$Command) {
  & $Command
  if ($LASTEXITCODE -ne 0) { throw "$What failed." }
}

Push-Location $Backend
try {
  if ($Action -eq 'fill') {
    Invoke-Step 'Filling the database' { node src/demo/fill.ts }
    Good 'The demo data is ready. Log in with one of the demo accounts on the login screen.'
  } else {
    # The dump comes from a temporary database, so no real accounts and no admin get into the file.
    $file = Join-Path $Backend 'db\dump\carp-demo-data.sql'
    New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
    Invoke-Step 'Removing the old temporary database' { & "$bin\dropdb.exe" --if-exists --force carp_dump }
    Invoke-Step 'Creating a temporary database' { & "$bin\createdb.exe" carp_dump }
    $env:PGDATABASE = 'carp_dump'
    Invoke-Step 'Filling the temporary database' { node src/demo/fill.ts --without-admin }
    Invoke-Step 'Saving the dump' { & "$bin\pg_dump.exe" --no-owner --no-privileges --encoding=UTF8 "--file=$file" carp_dump }
    Invoke-Step 'Removing the temporary database' { & "$bin\dropdb.exe" --force carp_dump }
    Good "Saved: $file"
  }
} finally {
  Pop-Location
  $env:PGPASSWORD = $null
  $env:PGDATABASE = $null
}
