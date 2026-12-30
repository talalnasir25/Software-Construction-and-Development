# Stops everything that start.cmd started.

. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

if (Stop-Started 'backend') { Good 'Backend: stopped.' } else { Say 'Backend: was not running.' }
& "$PSScriptRoot\db.ps1" stop
