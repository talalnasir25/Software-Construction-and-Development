# Builds the signed app and copies it to D:\SCD-Mobile-App\APK\Carp.apk.

. "$PSScriptRoot\common.ps1"

trap { Write-Host "$_" -ForegroundColor Red; exit 1 }

# Use the programs in the tools folder.
$flutter = Join-Path $Tools 'flutter\bin\flutter.bat'
if (-not (Test-Path $flutter)) { throw "Flutter is missing. Expected it in $flutter" }
$env:ANDROID_HOME     = Join-Path $Tools 'android-sdk'
$env:GRADLE_USER_HOME = Join-Path $Tools 'gradle'
$env:PUB_CACHE        = Join-Path $Tools 'pub-cache'
if (-not (Test-Path "$App\android\key.properties")) {
  Warn 'No signing key found (android\key.properties). The APK gets the debug key, so it cannot replace an app that was signed with the real key.'
}

$apkFolder = Join-Path $Root 'APK'
$apk = Join-Path $apkFolder 'Carp.apk'
New-Item -ItemType Directory -Force $apkFolder | Out-Null

Say 'Building the APK. This takes a few minutes...'
$timer = [Diagnostics.Stopwatch]::StartNew()
Push-Location $App
# The last two options make sure that no build helper keeps running and using memory.
& $flutter build apk --release --no-android-gradle-daemon -P kotlin.compiler.execution.strategy=in-process
$code = $LASTEXITCODE
Pop-Location
if ($code -ne 0) { throw 'The build failed. The reason is above.' }

Copy-Item "$App\build\app\outputs\flutter-apk\app-release.apk" $apk -Force
Good ('Done in {0:N0} s: {1} ({2:N0} MB)' -f $timer.Elapsed.TotalSeconds, $apk, ((Get-Item $apk).Length / 1MB))
