# Deploy Firestore rules/indexes and Cloud Functions (requires: firebase login).
param(
    [switch]$RulesOnly,
    [switch]$FunctionsOnly
)

$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root

if (-not (Test-Path "node_modules")) {
    npm install
}

npm run build --prefix functions

$firebase = Join-Path $Root "node_modules\.bin\firebase.cmd"
if (-not (Test-Path $firebase)) {
    $firebase = "npx"
    $npxArgs = @("firebase")
} else {
    $npxArgs = @()
}

if ($RulesOnly) {
    & $firebase @npxArgs deploy --only firestore:rules,firestore:indexes
    exit $LASTEXITCODE
}

if ($FunctionsOnly) {
    & $firebase @npxArgs deploy --only functions
    exit $LASTEXITCODE
}

& $firebase @npxArgs deploy --only firestore:rules,firestore:indexes,functions
