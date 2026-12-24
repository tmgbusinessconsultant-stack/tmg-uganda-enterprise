param(
    [Parameter(Mandatory = $false)]
    [ValidateSet("marketing_studio_byok_starter")]
    [string]$KitId = "marketing_studio_byok_starter",

    [Parameter(Mandatory = $false)]
    [string]$SourceRoot = ".",

    [Parameter(Mandatory = $true)]
    [string]$DestinationDir
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($DestinationDir)) {
    throw "DestinationDir must not be empty."
}

$resolvedRoot = (Resolve-Path -LiteralPath $SourceRoot).Path
$fullDest = [System.IO.Path]::GetFullPath($DestinationDir)

if ($fullDest.Equals($resolvedRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
    $fullDest.StartsWith($resolvedRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Unsafe DestinationDir: must be outside SourceRoot ($resolvedRoot)."
}

if (Test-Path -LiteralPath $fullDest) {
    $existingItems = Get-ChildItem -LiteralPath $fullDest -Force -ErrorAction SilentlyContinue
    if ($null -ne $existingItems -and $existingItems.Count -gt 0) {
        throw "Refusing to overwrite non-empty DestinationDir: $fullDest. Provide a new or empty directory."
    }
} else {
    New-Item -ItemType Directory -Force -Path $fullDest | Out-Null
}

$manifestPath = Join-Path $resolvedRoot "byok-factory\manifests\product_kits.json"
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw "Manifest missing: $manifestPath"
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$kit = $manifest.kits | Where-Object { $_.kitId -eq $KitId } | Select-Object -First 1
if ($null -eq $kit) {
    throw "Unknown KitId: $KitId"
}

$excludedPatterns = @(
    "\.env$",
    "google-services\.json$",
    "GoogleService-Info\.plist$",
    "firebase_options\.dart",
    "firebase-messaging-sw\.js",
    "\.jks$",
    "\.keystore$",
    "\.pem$",
    "\.p12$",
    "TMG_.*\.txt$"
)

foreach ($relModule in $kit.includedPaths) {
    $srcPath = Join-Path $resolvedRoot $relModule
    if (-not (Test-Path -LiteralPath $srcPath)) {
        throw "Allowlisted manifest path missing in source repository: $relModule"
    }
    $resolvedSource = (Resolve-Path -LiteralPath $srcPath).Path
    $dstPath = Join-Path $fullDest $relModule

    if ((Get-Item -LiteralPath $resolvedSource).PSIsContainer) {
        New-Item -ItemType Directory -Force -Path $dstPath | Out-Null
        $files = Get-ChildItem -LiteralPath $resolvedSource -Recurse -File
        foreach ($f in $files) {
            if ($f.FullName -match "\\node_modules\\" -or $f.FullName -match "\\\.git\\") { continue }
            $skip = $false
            foreach ($pat in $excludedPatterns) {
                if ($f.Name -match $pat) { $skip = $true; break }
            }
            if ($skip) { continue }

            $prefix = $resolvedSource.TrimEnd('\','/') + [System.IO.Path]::DirectorySeparatorChar
            if (-not $f.FullName.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Unsafe relative export path detected for $($f.FullName)."
            }
            $relativeFile = $f.FullName.Substring($prefix.Length)
            if ($relativeFile.StartsWith("..") -or [System.IO.Path]::IsPathRooted($relativeFile)) {
                throw "Unsafe relative export path detected: $relativeFile"
            }

            $targetFile = Join-Path $dstPath $relativeFile
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $targetFile) | Out-Null
            Copy-Item -LiteralPath $f.FullName -Destination $targetFile -Force
        }
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dstPath) | Out-Null
        Copy-Item -LiteralPath $resolvedSource -Destination $dstPath -Force
    }
}

foreach ($supportDir in @("templates", "documentation", "licensing")) {
    $sDir = Join-Path $resolvedRoot "byok-factory\$supportDir"
    if (Test-Path -LiteralPath $sDir) {
        Copy-Item -LiteralPath $sDir -Destination (Join-Path $fullDest $supportDir) -Recurse -Force
    }
}

# Require explicit buyer backend URL in exported Dart & Node files (zero TMG production default)
$utf8 = [System.Text.UTF8Encoding]::new($false)
$codeFiles = Get-ChildItem -LiteralPath $fullDest -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -in @(".dart", ".js") }
foreach ($cf in $codeFiles) {
    $txt = [System.IO.File]::ReadAllText($cf.FullName, $utf8)
    if ($txt -match "tmg-render-backend\.onrender\.com") {
        $scrubbed = $txt.Replace("https://onrender.com", "https://example.com").Replace("onrender.com", "example.com")
        [System.IO.File]::WriteAllText($cf.FullName, $scrubbed, $utf8)
    }
}

# Emit clean, secret-free BYOK lib/firebase_options.dart (buyer runs flutterfire configure or passes --dart-define)
$exportedLibDir = Join-Path $fullDest "lib"
if (Test-Path -LiteralPath $exportedLibDir) {
    $fbOptionsTemplate = @"
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static const String _apiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY', defaultValue: '');
  static const String _appId = String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '');
  static const String _messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID', defaultValue: '');
  static const String _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: '');

  static bool get isConfigured => _apiKey.isNotEmpty && _projectId.isNotEmpty;

  static FirebaseOptions get currentPlatform {
    if (!isConfigured) {
      throw UnsupportedError(
        'Buyer FirebaseOptions not configured yet. Run flutterfire configure or supply FIREBASE_WEB_API_KEY and FIREBASE_PROJECT_ID.',
      );
    }
    return const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
    );
  }
}
"@
    [System.IO.File]::WriteAllText((Join-Path $exportedLibDir "firebase_options.dart"), ($fbOptionsTemplate.TrimEnd() + "`n"), $utf8)
}

# Emit clean placeholder web/firebase-messaging-sw.js (zero TMG Firebase credentials)
$exportedWebDir = Join-Path $fullDest "web"
if (Test-Path -LiteralPath $exportedWebDir) {
    $swPlaceholder = @"
// Replace with your buyer Firebase Messaging Service Worker configuration
self.addEventListener('push', function(event) {});
"@
    [System.IO.File]::WriteAllText((Join-Path $exportedWebDir "firebase-messaging-sw.js"), ($swPlaceholder.TrimEnd() + "`n"), $utf8)
}

[System.IO.File]::WriteAllText((Join-Path $fullDest "BYOK_KIT_MANIFEST.json"), ($kit | ConvertTo-Json -Depth 5), $utf8)

# Generate CycloneDX 1.5 Software Bill of Materials (SBOM.json) with resolved Dart & Node dependency versions
$components = New-Object System.Collections.Generic.List[object]

$lockPath = Join-Path $fullDest "pubspec.lock"
if (Test-Path -LiteralPath $lockPath) {
    $lockLines = Get-Content -LiteralPath $lockPath
    $currentPkg = $null
    foreach ($ln in $lockLines) {
        if ($ln -match '^\s{2}([a-zA-Z0-9_]+):\s*$') {
            $currentPkg = $Matches[1]
        } elseif ($null -ne $currentPkg -and $ln -match '^\s{4}version:\s*"([^"]+)"') {
            $ver = $Matches[1]
            $components.Add([ordered]@{
                type = "library"
                name = $currentPkg
                version = $ver
                purl = "pkg:pub/$currentPkg@$ver"
            })
            $currentPkg = $null
        }
    }
}

$nodePkgPath = Join-Path $fullDest "render-backend\package.json"
if (Test-Path -LiteralPath $nodePkgPath) {
    $nodePkg = Get-Content -LiteralPath $nodePkgPath -Raw | ConvertFrom-Json
    if ($null -ne $nodePkg.dependencies) {
        foreach ($prop in $nodePkg.dependencies.PSObject.Properties) {
            $cleanVer = $prop.Value.ToString().TrimStart('^','~')
            $components.Add([ordered]@{
                type = "library"
                name = $prop.Name
                version = $cleanVer
                purl = "pkg:npm/$($prop.Name)@$cleanVer"
            })
        }
    }
}

$exportedFiles = Get-ChildItem -LiteralPath $fullDest -Recurse -File | Sort-Object FullName
$sbomObj = [ordered]@{
    bomFormat = "CycloneDX"
    specVersion = "1.5"
    version = 1
    metadata = [ordered]@{
        timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        component = [ordered]@{
            type = "application"
            name = $kit.kitId
            version = $manifest.schemaVersion
            description = $kit.displayName
        }
        properties = @(
            @{ name = "entryPoint"; value = $kit.entryPoint },
            @{ name = "totalExportedFiles"; value = "$($exportedFiles.Count)" }
        )
    }
    components = $components
}
[System.IO.File]::WriteAllText((Join-Path $fullDest "SBOM.json"), ($sbomObj | ConvertTo-Json -Depth 6), $utf8)

# Generate deterministic SHA256SUMS.txt across all exported files (excluding SHA256SUMS.txt itself)
$allForHash = Get-ChildItem -LiteralPath $fullDest -Recurse -File |
    Where-Object { $_.Name -ne "SHA256SUMS.txt" } |
    Sort-Object FullName
$rootPrefix = $fullDest.TrimEnd('\','/') + [System.IO.Path]::DirectorySeparatorChar
$hashLines = New-Object System.Collections.Generic.List[string]
foreach ($hf in $allForHash) {
    $rel = $hf.FullName.Substring($rootPrefix.Length).Replace('\','/')
    $sha = (Get-FileHash -LiteralPath $hf.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $hashLines.Add("$sha  $rel")
}
[System.IO.File]::WriteAllText((Join-Path $fullDest "SHA256SUMS.txt"), (($hashLines -join "`n") + "`n"), $utf8)

Write-Host "Exported clean BYOK kit '$KitId' (with SBOM.json & SHA256SUMS.txt) to $fullDest" -ForegroundColor Green
