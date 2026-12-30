# The PostgreSQL database. The first start also creates it.
#
#   powershell -ExecutionPolicy Bypass -File scripts\db.ps1 start
#   powershell -ExecutionPolicy Bypass -File scripts\db.ps1 stop
#   powershell -ExecutionPolicy Bypass -File scripts\db.ps1 status

param([ValidateSet('start', 'stop', 'status')][string]$Action = 'status')
. "$PSScriptRoot\common.ps1"

$bin       = Join-Path $Tools 'postgres\bin'
$data      = Join-Path $Tools 'postgres-data'
$adminFile = Join-Path $Tools 'postgres-superuser.txt'   # password of the database's own admin
$log       = Join-Path $Logs 'postgres.log'

if (-not (Test-Path "$bin\pg_ctl.exe")) { throw "PostgreSQL is missing. Expected it in $bin" }

# pg_ctl leaves the database running, so it gets a hidden window of its own.
function Invoke-PgCtl([string]$Arguments) {
  $process = Start-Process "$bin\pg_ctl.exe" "-D `"$data`" $Arguments" -WindowStyle Hidden -PassThru
  $null = $process.Handle    # without this line PowerShell forgets the exit code
  $process.WaitForExit()
  $process.ExitCode
}

function Test-Running { (Test-Path "$data\PG_VERSION") -and (Invoke-PgCtl 'status') -eq 0 }

function New-DataFolder {
  Say 'First start: creating the database files...'
  [IO.File]::WriteAllText($adminFile, (New-Secret))
  & "$bin\initdb.exe" -D $data -U postgres -A scram-sha-256 "--pwfile=$adminFile" `
    -E UTF8 --locale=C --locale-provider=builtin --builtin-locale=C.UTF-8 | Out-File "$Logs\initdb.log" -Encoding utf8
  if ($LASTEXITCODE -ne 0) { throw "Creating the database failed. See $Logs\initdb.log" }
  # Only programs on this PC can connect.
  Add-Content "$data\postgresql.conf" @"

# Carp settings
listen_addresses = '127.0.0.1'
port = $port
timezone = 'Asia/Karachi'
log_timezone = 'Asia/Karachi'
"@ -Encoding ascii
}

# Creates the "carp" user and its databases if they are missing.
function Initialize-CarpUser {
  $sql = @'
SELECT 'CREATE ROLE carp LOGIN CREATEDB' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'carp') \gexec
ALTER ROLE carp PASSWORD 'THE_PASSWORD';
SELECT 'CREATE DATABASE carp OWNER carp' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'carp') \gexec
SELECT 'CREATE DATABASE carp_test OWNER carp' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'carp_test') \gexec
'@.Replace('THE_PASSWORD', $settings.PGPASSWORD)
  $env:PGPASSWORD = [IO.File]::ReadAllText($adminFile).Trim()
  $sql | & "$bin\psql.exe" -X -q -v ON_ERROR_STOP=1 -h 127.0.0.1 -p $port -U postgres -d postgres | Out-Null
  $code = $LASTEXITCODE
  $env:PGPASSWORD = $null
  if ($code -ne 0) { throw 'Could not create the "carp" database user.' }
}

function Test-CarpLogin {
  $env:PGPASSWORD = $settings.PGPASSWORD
  & "$bin\psql.exe" -X -q -w -h 127.0.0.1 -p $port -U carp -d carp -c 'SELECT 1' 2>$null | Out-Null
  $ok = $LASTEXITCODE -eq 0
  $env:PGPASSWORD = $null
  $ok
}

Set-MissingSecret 'PGPASSWORD'
$settings = Read-Settings
$port = if ($settings.PGPORT) { $settings.PGPORT } else { 5433 }

switch ($Action) {
  'start' {
    if (Test-Running) {
      Say 'Database: already running.'
    } else {
      if (-not (Test-Path "$data\PG_VERSION")) { New-DataFolder }
      if ((Invoke-PgCtl "-l `"$log`" -w -t 60 start") -ne 0) { throw "The database did not start. See $log" }
      Good "Database: started on port $port."
    }
    # A failed login here means the first start was interrupted. This repairs it.
    $ErrorActionPreference = 'Continue'
    if (-not (Test-CarpLogin)) { Initialize-CarpUser }
    if (-not (Test-CarpLogin)) { throw 'The database runs, but the "carp" user cannot log in.' }
  }
  'stop' {
    if (Test-Running) {
      if ((Invoke-PgCtl '-m fast -w -t 60 stop') -ne 0) { throw "The database did not stop. See $log" }
      Good 'Database: stopped.'
    } else { Say 'Database: was not running.' }
  }
  'status' {
    if (Test-Running) { Good "Database: running on port $port." } else { Say 'Database: not running.' }
  }
}
