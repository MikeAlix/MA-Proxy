param([switch]$SkipPubGet)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'dev-env.ps1')

$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root 'thin_vpn'
$flutter = Join-Path $env:MA_PROXY_FLUTTER 'bin\flutter.bat'

Push-Location $project
try {
    if (-not $SkipPubGet) {
        & $flutter pub get
        if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)" }
    }
    & $flutter analyze --no-fatal-infos --no-fatal-warnings
    if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed ($LASTEXITCODE)" }
    & $flutter test
    if ($LASTEXITCODE -ne 0) { throw "flutter test failed ($LASTEXITCODE)" }
} finally {
    Pop-Location
}

& (Join-Path $PSScriptRoot 'build-windows.ps1') -SkipPubGet
if ($LASTEXITCODE -ne 0) { throw "Windows build failed ($LASTEXITCODE)" }
& (Join-Path $PSScriptRoot 'build-android.ps1') -SkipPubGet
if ($LASTEXITCODE -ne 0) { throw "Android build failed ($LASTEXITCODE)" }

& (Join-Path $PSScriptRoot 'update-checksums.ps1')
& (Join-Path $PSScriptRoot 'make-private-manifest.ps1')
