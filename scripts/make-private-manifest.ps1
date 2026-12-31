param(
    [string]$Version,
    [string]$OutputDir
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$pubspec = Get-Content -LiteralPath (Join-Path $root 'thin_vpn\pubspec.yaml') -Raw
$match = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+(\d+))?')
if (-not $Version) { $Version = $match.Groups[1].Value }
$build = $match.Groups[2].Value
if (-not $Version) { throw 'Could not determine version from pubspec.yaml' }
if (-not $build) { throw 'Could not determine build number from pubspec.yaml' }

$androidName = "MA-Proxy-Private-android-$Version-arm64.apk"
$windowsName = 'MA-Proxy-Private-portable-win64.zip'
$androidPath = Join-Path $dist $androidName
$windowsPath = Join-Path $dist $windowsName

# Public builds have no private artifacts in dist, so there is nothing to do.
if (-not (Test-Path -LiteralPath $androidPath)) {
    Write-Output "Private manifest skipped: no $androidPath"
    return
}

$baseUrl = 'https://ma.web-zapravka.ru/hbs83w83f9fdow8fhjwof/ma_proxy/apk/'
$manifest = [ordered]@{
    version = $Version
    build   = [int]$build
    android = [ordered]@{
        url    = $baseUrl + $androidName
        sha256 = (Get-FileHash -LiteralPath $androidPath -Algorithm SHA256).Hash
    }
}
if (Test-Path -LiteralPath $windowsPath) {
    $manifest['windows'] = [ordered]@{
        url    = $baseUrl + $windowsName
        sha256 = (Get-FileHash -LiteralPath $windowsPath -Algorithm SHA256).Hash
    }
}

$json = $manifest | ConvertTo-Json -Depth 5
if (-not $OutputDir) { $OutputDir = $dist }
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$out = Join-Path $OutputDir 'latest.json'
[IO.File]::WriteAllText($out, $json + "`n", [Text.UTF8Encoding]::new($false))
Write-Output "Wrote $out"
Get-Content -LiteralPath $out
