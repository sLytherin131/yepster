# Writes lib/firebase_options.dart (android) from android/app/google-services.json
param(
    [string]$ProjectId = "yepster-6dd70"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path $PSScriptRoot -Parent
$gsPath = Join-Path $Root "android\app\google-services.json"

if (-not (Test-Path $gsPath)) {
    Write-Error "Missing google-services.json. Run fetch_firebase_android.ps1 first."
}

$gs = Get-Content $gsPath -Raw | ConvertFrom-Json
$client = $gs.client | Where-Object {
    $_.client_info.android_client_info.package_name -eq "com.yepster.app"
} | Select-Object -First 1

if (-not $client) {
    Write-Error "No Android client for com.yepster.app in google-services.json"
}

$apiKey = $client.api_key[0].current_key
$appId = $client.client_info.mobilesdk_app_id
$senderId = $gs.project_info.project_number
$projId = $gs.project_info.project_id
$bucket = $gs.project_info.storage_bucket

if ([string]::IsNullOrWhiteSpace($apiKey) -or $apiKey -eq "REPLACE_ME") {
    Write-Error "apiKey still placeholder in google-services.json"
}

$authDomain = "${projId}.firebaseapp.com"
$outPath = Join-Path $Root "lib\firebase_options.dart"

$lines = @(
    "// Generated from android/app/google-services.json - project $projId",
    "// ignore_for_file: lines_longer_than_80_chars, avoid_classes_with_only_static_members",
    "import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;",
    "import 'package:flutter/foundation.dart'",
    "    show defaultTargetPlatform, kIsWeb, TargetPlatform;",
    "",
    "class DefaultFirebaseOptions {",
    "  static FirebaseOptions get currentPlatform {",
    "    if (kIsWeb) {",
    "      return web;",
    "    }",
    "    switch (defaultTargetPlatform) {",
    "      case TargetPlatform.android:",
    "        return android;",
    "      case TargetPlatform.iOS:",
    "        return ios;",
    "      case TargetPlatform.macOS:",
    "        return macos;",
    "      case TargetPlatform.windows:",
    "        throw UnsupportedError(",
    "          'DefaultFirebaseOptions have not been configured for windows.',",
    "        );",
    "      case TargetPlatform.linux:",
    "        throw UnsupportedError(",
    "          'DefaultFirebaseOptions have not been configured for linux.',",
    "        );",
    "      default:",
    "        throw UnsupportedError(",
    "          'DefaultFirebaseOptions are not supported for this platform.',",
    "        );",
    "    }",
    "  }",
    "",
    "  static const FirebaseOptions web = FirebaseOptions(",
    "    apiKey: '$apiKey',",
    "    appId: '$appId',",
    "    messagingSenderId: '$senderId',",
    "    projectId: '$projId',",
    "    authDomain: '$authDomain',",
    "    storageBucket: '$bucket',",
    "  );",
    "",
    "  static const FirebaseOptions android = FirebaseOptions(",
    "    apiKey: '$apiKey',",
    "    appId: '$appId',",
    "    messagingSenderId: '$senderId',",
    "    projectId: '$projId',",
    "    storageBucket: '$bucket',",
    "  );",
    "",
    "  static const FirebaseOptions ios = FirebaseOptions(",
    "    apiKey: '$apiKey',",
    "    appId: '$appId',",
    "    messagingSenderId: '$senderId',",
    "    projectId: '$projId',",
    "    storageBucket: '$bucket',",
    "    iosBundleId: 'com.yepster.app',",
    "  );",
    "",
    "  static const FirebaseOptions macos = FirebaseOptions(",
    "    apiKey: '$apiKey',",
    "    appId: '$appId',",
    "    messagingSenderId: '$senderId',",
    "    projectId: '$projId',",
    "    storageBucket: '$bucket',",
    "    iosBundleId: 'com.yepster.app',",
    "  );",
    "}"
)

$content = $lines -join "`n"
[System.IO.File]::WriteAllText($outPath, $content)
Write-Host "Updated $outPath"
