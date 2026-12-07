[CmdletBinding()]
param(
    [string]$DeviceId
)

$ErrorActionPreference = 'Stop'

$androidSdk = $env:ANDROID_SDK_ROOT
if (-not $androidSdk) {
    $androidSdk = $env:ANDROID_HOME
}

if (-not $androidSdk) {
    throw 'Set ANDROID_SDK_ROOT to your Android SDK folder before running this script.'
}

$adb = Join-Path $androidSdk 'platform-tools\adb.exe'
if (-not (Test-Path -LiteralPath $adb)) {
    throw "ADB was not found at '$adb'."
}

$flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
$flutter = $null
if ($flutterCommand) {
    $flutter = $flutterCommand.Source
} elseif ($env:FLUTTER_ROOT) {
    $flutterCandidate = Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'
    if (Test-Path -LiteralPath $flutterCandidate) {
        $flutter = $flutterCandidate
    }
}

if (-not $flutter) {
    throw 'Flutter was not found on PATH. Add the Flutter SDK bin folder to PATH or set FLUTTER_ROOT.'
}

$deviceOutput = & $adb devices
if ($LASTEXITCODE -ne 0) {
    throw 'ADB could not list Android devices.'
}

$connectedDevices = @(
    $deviceOutput |
        Select-Object -Skip 1 |
        ForEach-Object {
            if ($_ -match '^(\S+)\s+device(?:\s|$)') {
                $matches[1]
            }
        }
)

if ($DeviceId) {
    if ($connectedDevices -notcontains $DeviceId) {
        throw "Device '$DeviceId' is not connected and authorized. Check USB debugging and accept the phone's authorization prompt."
    }
} elseif ($connectedDevices.Count -eq 1) {
    $DeviceId = $connectedDevices[0]
} else {
    throw "Expected one authorized USB device, found $($connectedDevices.Count). Connect and authorize one device, or pass -DeviceId."
}

try {
    $health = Invoke-RestMethod `
        -Uri 'http://127.0.0.1:5001/health' `
        -TimeoutSec 3
} catch {
    throw 'The ProjectShield API is not reachable at http://127.0.0.1:5001. Start the backend, then run this script again.'
}

if ($health.status -ne 'success') {
    throw 'The ProjectShield API health check did not succeed.'
}

$cacheRoot = 'D:\ProjectShieldFlutterCache'
$pubCache = Join-Path $cacheRoot 'pub'
$gradleCache = Join-Path $cacheRoot 'gradle'
$tempDirectory = Join-Path $cacheRoot 'temp'

foreach ($directory in @($pubCache, $gradleCache, $tempDirectory)) {
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
}

$env:PUB_CACHE = $pubCache
$env:GRADLE_USER_HOME = $gradleCache
$env:TEMP = $tempDirectory
$env:TMP = $tempDirectory

& $adb -s $DeviceId reverse tcp:5001 tcp:5001
if ($LASTEXITCODE -ne 0) {
    throw "Could not create the USB API tunnel for device '$DeviceId'."
}

Push-Location $PSScriptRoot
try {
    & $flutter run `
        --device-id $DeviceId `
        --dart-define=API_BASE_URL=http://127.0.0.1:5001

    if ($LASTEXITCODE -ne 0) {
        throw 'Flutter run failed. See the Flutter output above for the specific build or device error.'
    }
} finally {
    Pop-Location
}
