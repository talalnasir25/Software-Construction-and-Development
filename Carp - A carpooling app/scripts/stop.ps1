# Stops everything that start.cmd started.

. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

& "$PSScriptRoot\tunnel.ps1" stop
if (Stop-Started 'backend') { Good 'Backend: stopped.' } else { Say 'Backend: was not running.' }
& "$PSScriptRoot\ai.ps1" stop
& "$PSScriptRoot\db.ps1" stop
