param(
    [switch]$SkipPubGet,
    [switch]$Arm64Only,
    [switch]$ResignOnly
)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'dev-env.ps1')

$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root 'thin_vpn'
$dist = Join-Path $root 'dist'
$flutter = Join-Path $env:MA_PROXY_FLUTTER 'bin\flutter.bat'
$buildTools = Join-Path $env:ANDROID_HOME 'build-tools\36.0.0'
$apksigner = Join-Path $buildTools 'apksigner.bat'
$zipalign = Join-Path $buildTools 'zipalign.exe'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

$keyProps = @{}
foreach ($line in Get-Content -LiteralPath (Join-Path $project 'android\key.properties')) {
    $trimmed = $line.Trim()
    if (-not $trimmed -or $trimmed.StartsWith('#')) { continue }
    $eq = $trimmed.IndexOf('=')
    if ($eq -lt 1) { continue }
    $keyProps[$trimmed.Substring(0, $eq).Trim()] = $trimmed.Substring($eq + 1).Trim()
}
foreach ($name in @('storePassword', 'keyPassword', 'keyAlias', 'storeFile')) {
    if (-not $keyProps[$name]) { throw "Missing $name in android/key.properties" }
}
$keystorePath = Join-Path $project ('android\app\' + $keyProps['storeFile'])
if (-not (Test-Path -LiteralPath $keystorePath)) { throw "Keystore not found: $keystorePath" }

$pubspec = Get-Content -LiteralPath (Join-Path $project 'pubspec.yaml') -Raw
$version = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)').Groups[1].Value
if (-not $version) { throw 'Could not read version from pubspec.yaml' }

function Invoke-ApkBuild {
    param([string]$Abi, [string]$Legacy, [string]$TargetPlatforms, [string]$Suffix)

    $target = Join-Path $dist ("MA-Proxy-android-$version-$Suffix.apk")
    if (-not $ResignOnly) {
        $env:MA_ABI = $Abi
        $env:MA_LEGACY_PACKAGING = $Legacy
        & $flutter build apk --release "--target-platform=$TargetPlatforms"
        if ($LASTEXITCODE -ne 0) { throw "flutter build apk ($Suffix) failed ($LASTEXITCODE)" }

        $source = Join-Path $project 'build\app\outputs\flutter-apk\app-release.apk'
        Copy-Item -LiteralPath $source -Destination $target -Force
    } elseif (-not (Test-Path -LiteralPath $target)) {
        throw "APK to re-sign not found: $target"
    }

    # AGP 9 writes only v2/v3. Re-sign with apksigner to add the JAR (v1)
    # signature required by some OEM installers while keeping v2/v3.
    $env:MA_STORE_PASS = $keyProps['storePassword']
    $env:MA_KEY_PASS = $keyProps['keyPassword']
    $signed = "$target.resign.tmp"
    if (Test-Path -LiteralPath $signed) { Remove-Item -LiteralPath $signed -Force }
    & $apksigner sign --min-sdk-version 21 --ks $keystorePath --ks-key-alias $keyProps['keyAlias'] --ks-pass env:MA_STORE_PASS --key-pass env:MA_KEY_PASS --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out $signed $target
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -LiteralPath $signed -Force -ErrorAction SilentlyContinue
        throw "apksigner sign failed for $Suffix ($LASTEXITCODE)"
    }
    Move-Item -LiteralPath $signed -Destination $target -Force

    $verifyOut = & $apksigner verify --verbose --print-certs $target 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $verifyOut -notmatch 'Verified using v2 scheme \(APK Signature Scheme v2\): true' -or $verifyOut -notmatch 'Verified using v3 scheme \(APK Signature Scheme v3\): true') {
        throw "apksigner v2/v3 verification failed for $Suffix ($LASTEXITCODE)"
    }
    $legacyOut = & $apksigner verify --verbose --min-sdk-version 21 --max-sdk-version 23 $target 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $legacyOut -notmatch 'Verified using v1 scheme \(JAR signing\): true') {
        throw "apksigner v1 verification failed for $Suffix ($LASTEXITCODE)"
    }
    ($verifyOut -split "`r?`n") | Where-Object { $_ -match 'Verifies|Verified using v[123] scheme|certificate SHA-256 digest|certificate DN' } | ForEach-Object { Write-Output ('  ' + $_.Trim()) }
    Write-Output '  v1 (legacy range 21-23): true'
    & $zipalign -c -P 16 4 $target
    if ($LASTEXITCODE -ne 0) { throw "zipalign check failed for $Suffix ($LASTEXITCODE)" }

    $hash = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
    Write-Output "Built: $target"
    Write-Output "SHA256: $hash"
}

Push-Location $project
try {
    if (-not $SkipPubGet -and -not $ResignOnly) {
        & $flutter pub get
        if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)" }
    }
    # The compact arm64 build is the primary Android artifact: compressed native
    # libraries keep the download small (about 58 MB) and are extracted by the
    # installer (extractNativeLibs=true).  This was the variant users installed
    # successfully on phones; it is now built as `arm64` instead of a fallback.
    Invoke-ApkBuild -Abi 'arm64' -Legacy 'true' -TargetPlatforms 'android-arm64' -Suffix 'arm64'
    if (-not $Arm64Only) {
        # Optional larger arm64 build with uncompressed native libraries: faster
        # first start, no extraction during install, but a ~158 MB download.
        Invoke-ApkBuild -Abi 'arm64' -Legacy 'false' -TargetPlatforms 'android-arm64' -Suffix 'arm64-uncompressed'
    }
    if (-not $Arm64Only) {
        Invoke-ApkBuild -Abi 'all' -Legacy 'true' -TargetPlatforms 'android-arm64,android-arm' -Suffix 'universal'
    }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-android.bat') -Destination (Join-Path $dist 'install-android.bat') -Force
} finally {
    Remove-Item Env:MA_ABI,Env:MA_LEGACY_PACKAGING,Env:MA_STORE_PASS,Env:MA_KEY_PASS -ErrorAction SilentlyContinue
    Pop-Location
}
