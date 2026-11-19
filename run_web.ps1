Set-Location "C:\Projects\tmg_app"
Write-Host "Launching TMG Uganda Enterprise on http://127.0.0.1:5555 (Hive storage preserved)..." -ForegroundColor Green
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=5555
