$ErrorActionPreference = "Stop"
Set-Location "C:\Projects\tmg_app"

Write-Host "`n==========================================================" -ForegroundColor Cyan
Write-Host "  TMG ENTERPRISE - SPRINT 5E FINAL COMMERCIAL CERTIFICATION" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Write-Host "`n[Gate 1/5] Full Flagship Flutter Static Analysis..." -ForegroundColor Yellow
flutter analyze --no-pub
if ($LASTEXITCODE -ne 0) { throw "Gate 1 failed: flutter analyze" }

Write-Host "`n[Gate 2/5] All 9 Marketing Studio and Buyer Isolation Test Suites..." -ForegroundColor Yellow
$allSuites = @(
    "test/ai_marketing_studio_sprint1_test.dart",
    "test/ai_marketing_studio_sprint2_test.dart",
    "test/ai_marketing_studio_sprint3_test.dart",
    "test/ai_marketing_studio_sprint4a_security_test.dart",
    "test/ai_marketing_studio_sprint4b_ui_test.dart",
    "test/ai_marketing_studio_sprint4c_auth_test.dart",
    "test/ai_marketing_studio_sprint4d_sync_test.dart",
    "test/ai_marketing_studio_sprint4e_quality_test.dart",
    "test/ai_marketing_studio_sprint5c_buyer_isolation_test.dart"
)
flutter test $allSuites --reporter compact
if ($LASTEXITCODE -ne 0) { throw "Gate 2 failed: Flutter test suites" }

Write-Host "`n[Gate 3/5] Node Render-Backend Security and AI Gateway Tests..." -ForegroundColor Yellow
Push-Location "render-backend"
try {
    npm test
    if ($LASTEXITCODE -ne 0) { throw "Gate 3 failed: render-backend tests" }
} finally {
    Pop-Location
}

Write-Host "`n[Gate 4/5] BYOK Factory Unit Tests (Config, Export, Checksums, Leak Guard)..." -ForegroundColor Yellow
$global:LASTEXITCODE = 0
& "byok-factory\tests\test_byok_factory.ps1"
if ($LASTEXITCODE -ne 0) { throw "Gate 4 failed: BYOK factory unit tests" }

Write-Host "`n[Gate 5/5] Clean-Room Buyer Independent Flutter Build (-t lib/byok_main.dart)..." -ForegroundColor Yellow
$global:LASTEXITCODE = 0
& "byok-factory\tests\test_clean_room_build.ps1"
if ($LASTEXITCODE -ne 0) { throw "Gate 5 failed: Clean-room buyer build" }

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "  ALL 5 FINAL RELEASE CERTIFICATION GATES PASSED!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
