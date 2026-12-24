param(
    [Parameter(Mandatory = $true)]
    [string]$PackageDir
)

$ErrorActionPreference = "Stop"
$libDir = Join-Path $PackageDir "lib"
if (-not (Test-Path -LiteralPath $libDir)) {
    throw "Missing lib/ directory in $PackageDir"
}

$missingImports = New-Object System.Collections.Generic.List[string]
$dartFiles = Get-ChildItem -LiteralPath $libDir -Recurse -Filter "*.dart" -File

foreach ($df in $dartFiles) {
    $lines = Get-Content -LiteralPath $df.FullName
    foreach ($line in $lines) {
        if ($line -match '^\s*import\s+[''"]([^''"]+)[''"]') {
            $uri = $Matches[1]
            if ($uri.StartsWith("dart:")) { continue }
            if ($uri.StartsWith("package:")) {
                if ($uri.StartsWith("package:tmg_app/")) {
                    $relPkg = $uri.Substring("package:tmg_app/".Length).Replace('/', '\')
                    $target = Join-Path $libDir $relPkg
                    if (-not (Test-Path -LiteralPath $target)) {
                        $missingImports.Add("$($df.FullName) -> $uri")
                    }
                }
                continue
            }
            $resolvedTarget = [System.IO.Path]::GetFullPath((Join-Path $df.DirectoryName $uri))
            if (-not (Test-Path -LiteralPath $resolvedTarget)) {
                $missingImports.Add("$($df.FullName) -> $uri")
            }
        }
    }
}

if ($missingImports.Count -gt 0) {
    foreach ($m in $missingImports) {
        Write-Host "MISSING_DART_IMPORT: $m" -ForegroundColor Red
    }
    throw "Dart dependency closure validation failed with $($missingImports.Count) missing import(s)."
}

Write-Host "Dart Dependency Closure Validation PASSED: all $($dartFiles.Count) Dart files have 100% resolved imports." -ForegroundColor Green
