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

foreach ($requiredRootFile in @("BYOK_KIT_MANIFEST.json", "pubspec.yaml", "firestore.rules", "lib/byok_main.dart", "lib/firebase_options.dart", "SBOM.json", "SHA256SUMS.txt")) {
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

$sumsPath = Join-Path $PackageDir "SHA256SUMS.txt"
if (Test-Path -LiteralPath $sumsPath) {
    $listedRelPaths = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $sumLines = Get-Content -LiteralPath $sumsPath | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    foreach ($sl in $sumLines) {
        if ($sl -match '^([0-9a-f]{64})\s+(.+)$') {
            $expectedHash = $Matches[1]
            $relPosix = $Matches[2].Trim()
            [void]$listedRelPaths.Add($relPosix)
            $relItem = $relPosix.Replace('/','\')
            $targetItem = Join-Path $PackageDir $relItem
            if (-not (Test-Path -LiteralPath $targetItem)) {
                $violations.Add("CHECKSUM_MISSING_FILE: $relItem")
            } else {
                $actualHash = (Get-FileHash -LiteralPath $targetItem -Algorithm SHA256).Hash.ToLowerInvariant()
                if ($actualHash -ne $expectedHash) {
                    $violations.Add("CHECKSUM_MISMATCH: $relItem")
                }
            }
        } else {
            $violations.Add("CHECKSUM_MALFORMED_LINE: $sl")
        }
    }

    $pkgRootPrefix = (Resolve-Path -LiteralPath $PackageDir).Path.TrimEnd('\','/') + [System.IO.Path]::DirectorySeparatorChar
    $diskFiles = Get-ChildItem -LiteralPath $PackageDir -Recurse -File | Where-Object { $_.Name -ne "SHA256SUMS.txt" }
    foreach ($df in $diskFiles) {
        $relDisk = $df.FullName.Substring($pkgRootPrefix.Length).Replace('\','/')
        if (-not $listedRelPaths.Contains($relDisk)) {
            $violations.Add("UNLISTED_FILE_TAMPER: $relDisk")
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
