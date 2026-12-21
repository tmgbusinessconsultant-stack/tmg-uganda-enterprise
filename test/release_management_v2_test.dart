import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/config/app_release_config.dart';

void main() {
  test('version.json separates Web and native installer versions with valid GitHub URLs', () {
    final file = File('version.json');
    expect(file.existsSync(), isTrue);

    final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(data['webVersion'], isNotEmpty);
    expect(data['androidVersion'], isNotEmpty);
    expect(data['windowsVersion'], isNotEmpty);
    expect(data['latestInstallerVersion'], isNotEmpty);

    // Backward-compatible legacy fields preserved
    expect(data['version'], equals(data['webVersion']));
    expect(data['latestVersion'], equals(data['webVersion']));

    // GitHub latest download endpoints match AppReleaseConfig
    expect(data['androidApkUrl'], equals(AppReleaseConfig.androidApkUrl));
    expect(data['windowsSetupUrl'], equals(AppReleaseConfig.windowsSetupUrl));
    expect(data['windowsZipUrl'], equals(AppReleaseConfig.windowsZipUrl));
  });
}
