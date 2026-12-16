# DhakaFlix Player - Local Windows Setup & APK Builder
# Run this script in PowerShell as Administrator if Flutter/Android SDK are not installed yet.

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "1. Checking required tools..." -ForegroundColor Cyan
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "Installing Git..." -ForegroundColor Yellow
    winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
}
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "Installing Flutter SDK..." -ForegroundColor Yellow
    winget install --id Google.Flutter -e --source winget --accept-package-agreements --accept-source-agreements
}

Write-Host "2. Generating Android & iOS platform folders..." -ForegroundColor Cyan
flutter create . --platforms=android,ios --project-name dhakaflix_player

Write-Host "3. Enabling HTTP cleartext traffic in AndroidManifest.xml (for http://172.16.50.x)..." -ForegroundColor Cyan
$manifestPath = "android\app\src\main\AndroidManifest.xml"
$manifest = Get-Content $manifestPath -Raw
if ($manifest -notmatch "android.permission.INTERNET") {
    $manifest = $manifest -replace "<application", "<uses-permission android:name=`"android.permission.INTERNET`" />`n    <application"
}
if ($manifest -notmatch "usesCleartextTraffic") {
    $manifest = $manifest -replace "<application ", "<application android:usesCleartextTraffic=`"true`" "
}
Set-Content -Path $manifestPath -Value $manifest -Encoding UTF8

Write-Host "4. Fetching packages and building Release APK..." -ForegroundColor Cyan
flutter pub get
flutter build apk --release

Write-Host "`nDONE! Your installable Android APK is ready at:" -ForegroundColor Green
Write-Host "$PSScriptRoot\build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
