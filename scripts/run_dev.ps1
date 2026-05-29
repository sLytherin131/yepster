# Run Flutter with Supabase dart-defines from supabase.local.env
#
# Usage:
#   .\scripts\run_dev.ps1
#   .\scripts\run_dev.ps1 -Device windows
#   .\scripts\run_dev.ps1 -Device chrome
#   .\scripts\run_dev.ps1 -- -d windows   # also works
param(
    [string]$Device = "",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $root "supabase.local.env"

if (-not (Test-Path $envFile)) {
    Write-Host "Missing $envFile" -ForegroundColor Red
    Write-Host "Copy supabase.local.env.example -> supabase.local.env and set SUPABASE_URL + SUPABASE_ANON_KEY."
    exit 1
}

Get-Content $envFile | ForEach-Object {
    $line = $_.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { return }
    if ($line -match '^\s*([^=]+)=(.*)$') {
        $name = $matches[1].Trim()
        $value = $matches[2].Trim().Trim('"')
        Set-Item -Path "env:$name" -Value $value
    }
}

if (-not $env:SUPABASE_URL -or -not $env:SUPABASE_ANON_KEY) {
    Write-Host "supabase.local.env must define SUPABASE_URL and SUPABASE_ANON_KEY." -ForegroundColor Red
    exit 1
}

if ($env:SUPABASE_URL -match '/rest/v1/?$') {
    $env:SUPABASE_URL = $env:SUPABASE_URL -replace '/rest/v1/?$', ''
    Write-Host "SUPABASE_URL: removed /rest/v1 suffix (use project root URL only)." -ForegroundColor Yellow
}

if ($env:SUPABASE_URL -like "postgresql://*") {
    Write-Host "SUPABASE_URL must be https://<ref>.supabase.co (API URL), not a Postgres connection string." -ForegroundColor Red
    exit 1
}

if (-not $env:SUPABASE_STORAGE_BUCKET) {
    $env:SUPABASE_STORAGE_BUCKET = "yepster-media"
}

$flutterRunArgs = @(
    "run",
    "--dart-define=SUPABASE_URL=$($env:SUPABASE_URL)",
    "--dart-define=SUPABASE_ANON_KEY=$($env:SUPABASE_ANON_KEY)",
    "--dart-define=SUPABASE_STORAGE_BUCKET=$($env:SUPABASE_STORAGE_BUCKET)"
)

if ($Device -ne "") {
    $flutterRunArgs += "-d"
    $flutterRunArgs += $Device
}

if ($FlutterArgs.Count -gt 0) {
    $flutterRunArgs += $FlutterArgs
}

Push-Location $root
try {
    & flutter @flutterRunArgs
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
