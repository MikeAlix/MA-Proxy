param(
    [string]$Core = ''
)

# Verifies that Hiddify-core (as bundled in MA Proxy) parses XHTTP, mKCP and
# XDRIVE share links plus the DNS tunnel link formats.  It exercises the same
# parser as the app's `parseContent` path (Hiddify-core's `parse` command), but
# does not need a running VPN or a real subscription.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Core) {
    $Core = Join-Path $root 'thin_vpn\core\win64\MAProxyCore.exe'
}
if (-not (Test-Path -LiteralPath $Core)) {
    throw "Core binary not found: $Core"
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('ma-proxy-link-check-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null
$coreDir = Split-Path -Parent (Resolve-Path -LiteralPath $Core).Path
$coreExe = Split-Path -Leaf $Core

$links = [ordered]@{
    'xhttp' = 'vless://11111111-1111-4111-8111-111111111111@example.com:443?encryption=none&security=tls&sni=example.com&type=xhttp&path=%2Ftest#xhttp-test'
    'mkcp' = 'vless://11111111-1111-4111-8111-111111111111@example.com:443?encryption=none&security=none&type=kcp&headerType=none&seed=abc#mkcp-test'
    'xdrive' = 'vless://dffb7646-1656-427a-8187-9c056a6a5fd5@127.0.0.1:1?encryption=mlkem768x25519plus.native.0rtt.9zy0chrl2-czYBSv11y34twAmvJlMoJIDhhMGc--lDo&security=tls&fp=chrome&type=xdrive&xdrive=%7B%22service%22%3A%22google-drive%22%2C%22remoteFolder%22%3A%221AbC%22%2C%22secrets%22%3A%5B%22id%22%2C%22secret%22%2C%22token%22%5D%2C%22pollIntervalMs%22%3A100%2C%22xmux%22%3A%7B%22maxConnections%22%3A%222-4%22%7D%2C%22address%22%3A%22216.239.38.120%22%2C%22port%22%3A443%7D#xdrive'
    'dnstt' = 'dnst://t.example.com/dnstt/socks?pubkey=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef&user=foo&password=bar#my-tunnel'
    'masterdns' = 'dnst://v.example.com/masterdns/socks?mkey=abcdef1234&encryption=5&user=foo&password=bar#md'
}

try {
    $allOutbounds = @()
    foreach ($name in $links.Keys) {
        $file = Join-Path $work "$name.txt"
        [IO.File]::WriteAllText($file, $links[$name], [Text.Encoding]::UTF8)
        Push-Location $coreDir
        try {
            $raw = & ".\$coreExe" parse $file 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) { throw "parse failed for $name ($LASTEXITCODE): $raw" }
        } finally {
            Pop-Location
        }
        $decoded = $raw | ConvertFrom-Json
        $outbounds = @($decoded.outbounds)
        if ($outbounds.Count -eq 0) { throw "no outbounds parsed for $name" }
        $allOutbounds += $outbounds
        $types = ($outbounds | ForEach-Object { $_.type } | Select-Object -Unique) -join ','
        Write-Output ("{0,-10} OK -> {1} outbound(s): {2}" -f $name, $outbounds.Count, $types)
    }

    $xhttp = $allOutbounds | Where-Object { $_.type -eq 'vless' -and $_.transport.type -eq 'xhttp' } | Select-Object -First 1
    $mkcp = $allOutbounds | Where-Object { $_.type -eq 'vless' -and $_.transport.type -eq 'mkcp' } | Select-Object -First 1
    $xdrive = $allOutbounds | Where-Object { $_.type -eq 'vless' -and $_.transport.type -eq 'xdrive' } | Select-Object -First 1
    $dnstt = $allOutbounds | Where-Object { $_.type -eq 'dnstt' } | Select-Object -First 1
    $masterdns = $allOutbounds | Where-Object { $_.type -eq 'masterdns' } | Select-Object -First 1
    if (-not $xhttp) { throw 'XHTTP outbound missing' }
    if (-not $mkcp) { throw 'mKCP outbound missing' }
    if (-not $xdrive) { throw 'XDRIVE outbound missing' }
    if (-not $dnstt) { throw 'DNSTT outbound missing' }
    if (-not $masterdns) { throw 'MasterDNS outbound missing' }
    Write-Output 'All five link formats parsed successfully.'
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
