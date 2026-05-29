# Downloads google-services.json via Firebase CLI (no FlutterFire).
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId
)

$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root

$firebaseBin = Join-Path $Root "node_modules\.bin"
$env:PATH = "$firebaseBin;$env:PATH"

if (-not (Test-Path "$Root\node_modules\firebase-tools")) {
    npm install
}

Write-Host "Listing Firebase apps for $ProjectId..."
$json = firebase apps:list --project $ProjectId --json | ConvertFrom-Json
$androidApp = $json.result | Where-Object {
    $_.platform -eq "ANDROID" -and $_.namespace -eq "com.yepster.app"
} | Select-Object -First 1

if (-not $androidApp) {
    Write-Error "Android app com.yepster.app not found. Register it in Firebase Console first."
}

$appId = $androidApp.appId
Write-Host "Downloading SDK config for app $appId ..."
$outFile = Join-Path $Root "android\app\google-services.json"
if (Test-Path $outFile) {
    Remove-Item $outFile -Force
}
firebase apps:sdkconfig ANDROID $appId --project $ProjectId --out $outFile

if (-not (Test-Path $outFile)) {
    Write-Error "google-services.json was not created"
}

Write-Host "Saved $outFile"
& "$Root\scripts\sync_firebase_options_from_android.ps1" -ProjectId $ProjectId
