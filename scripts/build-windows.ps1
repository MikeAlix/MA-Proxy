param(
    [switch]$SkipPubGet,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'dev-env.ps1')

$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root 'thin_vpn'
$dist = Join-Path $root 'dist'
$flutter = Join-Path $env:MA_PROXY_FLUTTER 'bin\flutter.bat'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

if (-not $SkipBuild) {
    Push-Location $project
    try {
        if (-not $SkipPubGet) {
            & $flutter pub get
            if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)" }
        }
        & $flutter build windows --release
        if ($LASTEXITCODE -ne 0) { throw "flutter build windows failed ($LASTEXITCODE)" }
    } finally {
        Pop-Location
    }
}

$release = Join-Path $project 'build\windows\x64\runner\Release'
$required = @('MAProxy.exe', 'MAProxyCore.exe', 'hiddify-core.dll', 'libcronet.dll', 'data\flutter_assets')
foreach ($item in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $release $item))) {
        throw "Missing Windows build output: $item"
    }
}

$stageParent = Join-Path $env:TEMP ('ma-proxy-win-stage-' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path $stageParent 'MA Proxy'
New-Item -ItemType Directory -Force -Path $stage | Out-Null
try {
    Get-ChildItem -LiteralPath $release -Force |
        Where-Object { $_.Name -ne 'portable_data' } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $stage -Recurse -Force }
    foreach ($doc in @('README.md', 'LICENSE.md', 'THIRD_PARTY_NOTICES.md')) {
        Copy-Item -LiteralPath (Join-Path $project $doc) -Destination $stage -Force
    }

    $zip = Join-Path $dist 'MA-Proxy-portable-win64.zip'
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    $sevenZip = 'C:\Program Files\7-Zip\7z.exe'
    if (Test-Path -LiteralPath $sevenZip) {
        Push-Location $stageParent
        try {
            & $sevenZip a -tzip $zip 'MA Proxy' -mx=9 | Select-Object -Last 6
            if ($LASTEXITCODE -ne 0) { throw "7z packaging failed ($LASTEXITCODE)" }
        } finally {
            Pop-Location
        }
    } else {
        Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
    }
    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    Write-Output "Built: $zip"
    Write-Output "SHA256: $hash"
} finally {
    Remove-Item -LiteralPath $stageParent -Recurse -Force -ErrorAction SilentlyContinue
}
