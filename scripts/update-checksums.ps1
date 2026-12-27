param([string]$Version)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'

if (-not $Version) {
    $pubspec = Get-Content -LiteralPath (Join-Path $root 'thin_vpn\pubspec.yaml') -Raw
    $Version = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)').Groups[1].Value
}
if (-not $Version) { throw 'Could not determine version' }

$assets = @(
    'MA-Proxy-portable-win64.zip',
    "MA-Proxy-android-$Version-arm64.apk",
    "MA-Proxy-android-$Version-universal.apk"
)
$uncompressedAsset = "MA-Proxy-android-$Version-arm64-uncompressed.apk"
if (Test-Path -LiteralPath (Join-Path $dist $uncompressedAsset)) {
    $assets += $uncompressedAsset
}

$lines = @()
foreach ($name in $assets) {
    $path = Join-Path $dist $name
    if (-not (Test-Path -LiteralPath $path)) { throw "Missing release asset: $path" }
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    $lines += "$hash  $name"
}

$out = Join-Path $dist 'SHA256SUMS.txt'
[IO.File]::WriteAllText($out, (($lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
Get-Content -LiteralPath $out
