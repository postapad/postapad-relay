# Deploys the Postapad relay to Cloudflare Workers (free plan). Windows PowerShell 5.1 or PowerShell 7.
#
# Same steps as deploy.sh: download the pinned bundle from the relay release, check its SHA-256 against
# the digest pinned in checksums.txt (committed in this kit, not taken from the release), and only then
# run wrangler from inside the bundle.
#
#   .\deploy.ps1                    deploy (or update) the relay
#   .\deploy.ps1 wrangler <args>    run any wrangler command for the relay, e.g. secret put, tail

param(
    [Parameter(Position = 0)]
    [string]$Command = 'deploy',
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

# Native commands write to stderr; with 'Stop' Windows PowerShell 5.1 would turn that into a terminating error.
$ErrorActionPreference = 'Continue'

$RelayVersion = if ($env:POSTAPAD_RELAY_VERSION) { $env:POSTAPAD_RELAY_VERSION } else { '0.1.0' }
$WranglerVersion = '4.167.0'
$ReleaseRepo = 'postapad/postapad'

$Here = $PSScriptRoot
$Bundle = "postapad-relay-cf-$RelayVersion"
$Work = Join-Path $Here '.work'
$Base = "https://github.com/$ReleaseRepo/releases/download/relay-v$RelayVersion"

function Fail([string]$Message) {
    Write-Host "error: $Message" -ForegroundColor Red
    exit 1
}

if ($Command -ne 'deploy' -and $Command -ne 'wrangler') {
    Fail 'usage: .\deploy.ps1 [deploy | wrangler <args>]'
}

foreach ($tool in 'node', 'npx', 'tar') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Fail "$tool is needed. Install Node.js (LTS) from https://nodejs.org and run this again."
    }
}

if (Test-Path $Work) { Remove-Item -Recurse -Force $Work }
New-Item -ItemType Directory -Force -Path $Work | Out-Null

$TarPath = Join-Path $Work "$Bundle.tar.gz"
$SumsPath = Join-Path $Here 'checksums.txt'

Write-Host "Downloading relay $RelayVersion from the release..."
try {
    Invoke-WebRequest -UseBasicParsing -Uri "$Base/$Bundle.tar.gz" -OutFile $TarPath -ErrorAction Stop
} catch {
    Fail "download failed ($Base). Is relay-v$RelayVersion published?"
}

if (-not (Test-Path $SumsPath)) { Fail 'checksums.txt is missing next to this script. Nothing was deployed.' }
$entry = Get-Content $SumsPath | Where-Object {
    (($_ -split '\s+')[-1]).TrimStart('*') -eq "$Bundle.tar.gz"
} | Select-Object -First 1
if (-not $entry) { Fail "checksums.txt has no pinned digest for $Bundle.tar.gz (relay $RelayVersion). Get a newer copy of this kit. Nothing was deployed." }
$expected = ($entry -split '\s+')[0]
$actual = (Get-FileHash -Algorithm SHA256 -Path $TarPath).Hash
if ($actual -ine $expected) {
    Fail "checksum mismatch for $Bundle.tar.gz. The download is not the bundle this kit pins. Nothing was deployed."
}
Write-Host 'Checksum OK.'

& tar -xzf $TarPath -C $Work
if ($LASTEXITCODE -ne 0) { Fail 'could not unpack the bundle.' }

$RelayDir = Join-Path $Work "$Bundle\relay-cf"
$Template = Join-Path $RelayDir 'wrangler.toml.template'
if (-not (Test-Path $Template)) { Fail 'the bundle has no relay-cf\wrangler.toml.template.' }

# Your settings live in wrangler.toml next to this script; the first run creates it from the template.
$Config = Join-Path $Here 'wrangler.toml'
if (-not (Test-Path $Config)) {
    Copy-Item $Template $Config
    Write-Host 'Created wrangler.toml from the template. Edit it for your own settings; later runs keep your copy.'
}
Copy-Item $Config (Join-Path $RelayDir 'wrangler.toml') -Force

Push-Location $RelayDir
try {
    if ($Command -eq 'wrangler') {
        & npx --yes "wrangler@$WranglerVersion" @Rest
        exit $LASTEXITCODE
    }

    $output = & npx --yes "wrangler@$WranglerVersion" deploy 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    if ($code -ne 0) {
        Fail "wrangler deploy failed. If the message says you are not logged in, run 'npx wrangler login', then .\deploy.ps1 again."
    }
} finally {
    Pop-Location
}

$text = $output -join "`n"
$match = [regex]::Match($text, 'https://[A-Za-z0-9.-]+\.workers\.dev')
Write-Host ''
Write-Host "Relay $RelayVersion is deployed."
if ($match.Success) {
    Write-Host 'Paste this address into Postapad (Settings > Sharing > Relays > Add):'
    Write-Host ('  ' + ($match.Value -replace '^https://', 'wss://') + '/')
} else {
    Write-Host 'Paste the wss:// address of your route into Postapad (Settings > Sharing > Relays > Add).'
}
Write-Host 'If you set your own route in wrangler.toml, use that address instead.'
