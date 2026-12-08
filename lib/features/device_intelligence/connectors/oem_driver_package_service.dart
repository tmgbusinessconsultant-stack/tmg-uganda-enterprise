import 'dart:io';

class DetectedOemDriverPackage {
  const DetectedOemDriverPackage({
    required this.brandLabel,
    required this.driveOrPath,
    required this.installerPath,
    required this.isInstalled,
  });
  final String brandLabel;
  final String driveOrPath;
  final String installerPath;
  final bool isInstalled;
}

class OemDriverPackageService {
  static Future<List<DetectedOemDriverPackage>> scanAvailablePackages() async {
    final found = <DetectedOemDriverPackage>[];
    if (!Platform.isWindows) return found;
    try {
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        r'''
$vols = Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 5 -and $_.VolumeName }
foreach ($v in $vols) {
  $drv = $v.DeviceID + "\"
  $exe = Get-ChildItem -Path $drv -Filter "*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
  $exePath = if ($exe) { $exe.FullName } else { $drv }
  Write-Output "$($v.VolumeName)|$drv|$exePath"
}
''',
      ]);
      if (res.exitCode == 0) {
        for (final raw in res.stdout.toString().split(RegExp(r'\r?\n'))) {
          final line = raw.trim();
          if (!line.contains('|')) continue;
          final parts = line.split('|');
          final vol = parts[0].trim();
          final drv = parts.length > 1 ? parts[1].trim() : '';
          final exe = parts.length > 2 ? parts[2].trim() : drv;
          found.add(
            DetectedOemDriverPackage(
              brandLabel: '$vol (USB CD-ROM)',
              driveOrPath: drv,
              installerPath: exe,
              isInstalled: false,
            ),
          );
        }
      }
    } catch (_) {}
    const toolPaths = [
      (
        'Android ADB & Fastboot Platform-Tools',
        r'tools\platform-tools\adb.exe',
      ),
      (
        'TMG Device Studio Bundled ADB/Fastboot',
        r'apps\tmg_device_studio\installer\platform-tools\adb.exe',
      ),
    ];
    for (final (label, path) in toolPaths) {
      if (File(path).existsSync()) {
        found.add(
          DetectedOemDriverPackage(
            brandLabel: label,
            driveOrPath: path,
            installerPath: path,
            isInstalled: true,
          ),
        );
      }
    }
    return found;
  }

  static Future<bool> launchInstaller(String path) async {
    if (!Platform.isWindows || path.trim().isEmpty) return false;
    try {
      await Process.start('cmd', [
        '/c',
        'start',
        '',
        path,
      ], mode: ProcessStartMode.detached);
      return true;
    } catch (_) {
      return false;
    }
  }
}
