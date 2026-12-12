[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:Path += ";C:\src\flutter\bin"
Set-Location "C:\Projects\tmg_app"

Write-Host "=====================================================" -ForegroundColor Cyan
Write-Host "   TMG GLOBAL BUSINESS OS - ENTERPRISE BUILD MENU    " -ForegroundColor Cyan
Write-Host "=====================================================" -ForegroundColor Cyan
Write-Host "1. Launch Live App in Chrome (Test Mode)"
Write-Host "2. Build Production Web Folder (Firebase / Global Hosting)"
Write-Host "3. Build Android APK (Mobile Release)"
Write-Host "4. Run Static Analysis (flutter analyze)"
Write-Host "5. Run Automated Test Suite (flutter test)"
Write-Host "6. Build Windows Desktop App (flutter build windows)"
$choice = Read-Host "Enter 1, 2, 3, 4, 5, or 6"

if ($choice -eq "1") {
    flutter run -d chrome
} elseif ($choice -eq "2") {
    flutter build web --wasm --release --base-href "/"
    if (Test-Path "web\CNAME") { Copy-Item "web\CNAME" "build\web\CNAME" -Force }
    if (Test-Path "web\_redirects") { Copy-Item "web\_redirects" "build\web\_redirects" -Force }
    Write-Host "Web build ready at: C:\Projects\tmg_app\build\web" -ForegroundColor Green
    explorer "C:\Projects\tmg_app\build\web"
} elseif ($choice -eq "3") {
    flutter build apk --release
    Write-Host "Android APK ready at: C:\Projects\tmg_app\build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
} elseif ($choice -eq "4") {
    flutter analyze --no-pub
} elseif ($choice -eq "5") {
    flutter test
} elseif ($choice -eq "6") {
    flutter build windows --release
    Write-Host "Windows Desktop build ready at: C:\Projects\tmg_app\build\windows\x64\runner\Release" -ForegroundColor Green
} else {
    Write-Host "Invalid choice. Run .\START-TMG-APP.ps1 again." -ForegroundColor Yellow
}