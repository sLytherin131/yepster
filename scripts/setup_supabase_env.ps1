# Copy supabase.local.env.example -> supabase.local.env if missing.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$example = Join-Path $root "supabase.local.env.example"
$target = Join-Path $root "supabase.local.env"

if (Test-Path $target) {
    Write-Host "Already exists: $target"
    exit 0
}

if (-not (Test-Path $example)) {
    Write-Host "Missing $example" -ForegroundColor Red
    exit 1
}

Copy-Item $example $target
Write-Host "Created $target"
Write-Host "Edit the file: set SUPABASE_ANON_KEY (API URL is already the HTTPS form)."
Write-Host "Do NOT use postgresql:// as SUPABASE_URL."
