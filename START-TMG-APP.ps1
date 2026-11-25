[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:Path += ";C:\src\flutter\bin"
Set-Location "C:\Projects\tmg_app"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "   TMG UGANDA APP - LAUNCH & BUILD MENU   " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "1. Launch Live App in Chrome (Test Mode)"
Write-Host "2. Build Production Web Folder (For Netlify / Online Hosting)"
Write-Host "3. Build Android APK (Requires Android Studio SDK)"
$choice = Read-Host "Enter 1, 2, or 3"

if ($choice -eq "1") {
    flutter run -d chrome
} elseif ($choice -eq "2") {
    flutter build web --release
    Write-Host "Web build ready at: C:\Projects\tmg_app\build\web" -ForegroundColor Green
    explorer "C:\Projects\tmg_app\build\web"
} elseif ($choice -eq "3") {
    flutter build apk --release
    Write-Host "Android APK ready at: C:\Projects\tmg_app\build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
} else {
    Write-Host "Invalid choice. Run .\START-TMG-APP.ps1 again." -ForegroundColor Yellow
}
