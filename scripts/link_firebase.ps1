# Links Firebase project yepster app (Android-first; avoids FlutterFire 1.0 web bug).
#
# Usage:
#   .\scripts\link_firebase.ps1 -ProjectId yepster-6dd70
#
# If flutterfire fails with "Null is not a subtype of String", this script
# falls back to Firebase CLI download (fetch_firebase_android.ps1).

param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId
)

$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root

$ProjectId = $ProjectId.Trim()
if ([string]::IsNullOrWhiteSpace($ProjectId)) {
    Write-Error "ProjectId wajib diisi, contoh: -ProjectId yepster-6dd70"
}

if (-not (Test-Path "$Root\node_modules\firebase-tools")) {
    Write-Host "==> npm install..."
    npm install
}

$firebaseBin = Join-Path $Root "node_modules\.bin"
$pubBin = Join-Path $env:LOCALAPPDATA "Pub\Cache\bin"
$env:PATH = "$firebaseBin;$pubBin;$env:PATH"

Write-Host "==> Firebase CLI..."
& firebase --version

function Test-FirebaseLinked {
    if (-not (Test-Path "lib\firebase_options.dart")) { return $false }
    $t = Get-Content "lib\firebase_options.dart" -Raw
    return ($t -notmatch "REPLACE_ME")
}

# Try FlutterFire — Android only (web/ios often crash on flutterfire_cli 1.0.0 + old Dart)
Write-Host "==> FlutterFire (android only)..."
dart pub global activate flutterfire_cli 2>$null

$flutterfire = Join-Path $pubBin "flutterfire.bat"
$flutterfireOk = $false

if (Test-Path $flutterfire) {
    & $flutterfire configure `
        --project=$ProjectId `
        --platforms=android `
        --android-package-name=com.yepster.app `
        --out=lib/firebase_options.dart `
        --yes 2>&1

    if ($LASTEXITCODE -eq 0 -and (Test-FirebaseLinked)) {
        $flutterfireOk = $true
        Write-Host "FlutterFire configure berhasil."
    } else {
        Write-Warning "FlutterFire gagal atau belum menulis config — memakai fallback Firebase CLI."
    }
} else {
    Write-Warning "flutterfire tidak di PATH — memakai fallback Firebase CLI."
}

if (-not $flutterfireOk) {
    Write-Host "==> Fallback: unduh google-services.json + generate firebase_options..."
    & "$Root\scripts\fetch_firebase_android.ps1" -ProjectId $ProjectId
}

if (-not (Test-Path "android\app\google-services.json")) {
    Write-Error "android/app/google-services.json tidak ada."
}

if (-not (Test-FirebaseLinked)) {
    & "$Root\scripts\sync_firebase_options_from_android.ps1" -ProjectId $ProjectId
}

if (-not (Test-FirebaseLinked)) {
    Write-Error @"
Masih ada REPLACE_ME di firebase_options.dart.
Unduh manual: Firebase Console → Project settings → Your apps → Android → google-services.json
Lalu jalankan: .\scripts\sync_firebase_options_from_android.ps1
"@
}

Write-Host "Selesai. Firebase terhubung ke '$ProjectId'."
