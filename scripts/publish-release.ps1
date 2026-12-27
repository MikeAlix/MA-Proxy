param(
    [string]$Version,
    [string]$Repo = 'MikeAlix/MA-Proxy',
    [switch]$Draft,
    [switch]$Prerelease
)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'

if (-not $Version) {
    $pubspec = Get-Content -LiteralPath (Join-Path $root 'thin_vpn\pubspec.yaml') -Raw
    $Version = [regex]::Match($pubspec, '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)').Groups[1].Value
}
if (-not $Version) { throw 'Could not determine version' }
$tag = "v$Version"

$notes = Join-Path $root "docs\releases\$tag.md"
if (-not (Test-Path -LiteralPath $notes)) { throw "Release notes not found: $notes" }

$assets = @(
    (Join-Path $dist 'MA-Proxy-portable-win64.zip'),
    (Join-Path $dist "MA-Proxy-android-$Version-arm64.apk"),
    (Join-Path $dist "MA-Proxy-android-$Version-universal.apk"),
    (Join-Path $dist 'SHA256SUMS.txt'),
    (Join-Path $dist 'install-android.bat')
    )
    $uncompressedAsset = Join-Path $dist "MA-Proxy-android-$Version-arm64-uncompressed.apk"
    if (Test-Path -LiteralPath $uncompressedAsset) { $assets = @($uncompressedAsset) + $assets }
foreach ($asset in $assets) {
    if (-not (Test-Path -LiteralPath $asset)) { throw "Missing release asset: $asset" }
}

$checksumPath = Join-Path $dist 'SHA256SUMS.txt'
$checksums = @{}
foreach ($line in Get-Content -LiteralPath $checksumPath) {
    if ($line -match '^([0-9A-Fa-f]{64})\s+(.+)$') {
        $name = $Matches[2]
        $expected = $Matches[1].ToUpperInvariant()
        $path = Join-Path $dist $name
        if (-not (Test-Path -LiteralPath $path)) { throw "Checksum refers to a missing file: $name" }
        $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        if ($actual -ne $expected) { throw "Checksum mismatch for $name. Run scripts/update-checksums.ps1 and commit the result." }
        $checksums[$name] = $expected
    }
}
foreach ($name in @('MA-Proxy-portable-win64.zip', "MA-Proxy-android-$Version-arm64.apk", "MA-Proxy-android-$Version-universal.apk")) {
    if (-not $checksums.ContainsKey($name)) { throw "SHA256SUMS.txt has no entry for $name. Run scripts/update-checksums.ps1 and commit it." }
}

$status = & git -C $root status --porcelain
if ($status) { throw 'Working tree is not clean. Commit and push changes before publishing a release.' }

$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh) {
    $candidate = 'C:\Program Files\GitHub CLI\gh.exe'
    if (Test-Path -LiteralPath $candidate) { $gh = $candidate } else { throw 'GitHub CLI (gh) not found' }
}
& $gh auth status 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not authenticated' }

& git -C $root fetch origin main 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not fetch origin/main' }
$head = (& git -C $root rev-parse HEAD).Trim()
$remote = (& git -C $root rev-parse origin/main).Trim()
if ($head -ne $remote) { throw 'Local main is not pushed to origin/main. Push first.' }

& $gh release view $tag --repo $Repo 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) { throw "Release $tag already exists in $Repo" }

$tagCommit = & git -C $root rev-list -n 1 $tag 2>$null
if ($LASTEXITCODE -eq 0 -and $tagCommit) {
    if ($tagCommit.Trim() -ne $head) { throw "Tag $tag points to $tagCommit, expected $head" }
} else {
    & git -C $root tag -a $tag -m "MA Proxy $Version"
    if ($LASTEXITCODE -ne 0) { throw "Could not create tag $tag" }
}
& git -C $root push origin $tag
if ($LASTEXITCODE -ne 0) { throw "Could not push tag $tag" }

$ghArgs = @('release', 'create', $tag) + $assets + @(
    '--repo', $Repo,
    '--verify-tag',
    '--title', "MA Proxy $Version",
    '--notes-file', $notes
)
if ($Draft) { $ghArgs += '--draft' }
if ($Prerelease) { $ghArgs += '--prerelease' }

& $gh @ghArgs
if ($LASTEXITCODE -ne 0) { throw "GitHub release creation failed ($LASTEXITCODE)" }
& $gh release view $tag --repo $Repo --json url --jq .url
