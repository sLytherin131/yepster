# Installs deps, builds Cloud Functions, and verifies Flutter (Phase 0).
$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root

Write-Host "==> Root npm (firebase-tools)..."
if (-not (Test-Path "node_modules")) {
    npm install
}

Write-Host "==> Functions npm install + build..."
Push-Location functions
if (-not (Test-Path "node_modules")) {
    npm install
}
npm run build
if (-not (Test-Path "lib\index.js")) {
    throw "functions/lib/index.js missing after build"
}
Pop-Location

Write-Host "==> Flutter pub get, analyze, test..."
flutter pub get
flutter analyze
flutter test

Write-Host ""
Write-Host "Phase 0 setup OK."
Write-Host "For a REAL Firebase project, run: .\scripts\link_firebase.ps1"
Write-Host "For local emulators: npm run emulators (from repo root, after npm install)"
