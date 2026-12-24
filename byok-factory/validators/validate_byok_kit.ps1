param(
    [Parameter(Mandatory = $true)]
    [string]$PackageDir
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $PackageDir)) {
    throw "Package directory not found: $PackageDir"
}

$violations = New-Object System.Collections.Generic.List[string]
$forbiddenFileRegex = '(\.env$|google-services\.json$|GoogleService-Info\.plist$|\.jks$|\.keystore$|\.pem$|\.p12$|\.pfx$|TMG_.*\.txt$)'
$secretContentPatterns = @(
    'AIza[0-9A-Za-z\-_]{35}',
    '-----BEGIN (RSA |EC )?PRIVATE KEY-----',
    'tmg-render-backend\.onrender\.com',
    'sk_live_[0-9a-zA-Z]{24,}',
    'FLWSECK-[0-9a-zA-Z\-]+',
    '"type"\s*:\s*"service_account"'
)

foreach ($requiredRootFile in @("BYOK_KIT_MANIFEST.json", "pubspec.yaml", "firestore.rules", "lib/byok_main.dart", "lib/firebase_options.dart")) {
    if (-not (Test-Path -LiteralPath (Join-Path $PackageDir $requiredRootFile))) {
        $violations.Add("MISSING_REQUIRED_FILE: $requiredRootFile")
    }
}

$files = Get-ChildItem -LiteralPath $PackageDir -Recurse -File
foreach ($f in $files) {
    if ($f.FullName -match "\\(lib|web|android|windows|render-backend)\\tmg_app\\") {
        $violations.Add("NESTED_PATH_BUG: $($f.FullName)")
    }
    if ($f.Name -match $forbiddenFileRegex) {
        $violations.Add("FORBIDDEN_FILE: $($f.FullName)")
    }
    if ($f.Extension -in @(".dart", ".js", ".json", ".yaml", ".yml", ".env", ".md", ".txt", ".ps1", ".rules")) {
        $content = Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
        if (-not [string]::IsNullOrEmpty($content)) {
            foreach ($pat in $secretContentPatterns) {
                if ($content -match $pat) {
                    $violations.Add("SECRET_OR_PROD_REF ($pat) in $($f.FullName)")
                }
            }
        }
    }
}

if ($violations.Count -gt 0) {
    foreach ($v in $violations) {
        Write-Host "VIOLATION: $v" -ForegroundColor Red
    }
    throw "BYOK package validation failed with $($violations.Count) violation(s)."
}

Write-Host "BYOK Package Validation PASSED: 0 secrets, 0 forbidden files, clean paths & manifest verified." -ForegroundColor Green
