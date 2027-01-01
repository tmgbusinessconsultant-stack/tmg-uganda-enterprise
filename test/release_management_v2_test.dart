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
  test('Release download URLs are valid HTTPS URLs', () {
    final urls = [
      AppReleaseConfig.androidApkUrl,
      AppReleaseConfig.windowsSetupUrl,
      AppReleaseConfig.windowsZipUrl,
    ];

    for (final url in urls) {
      final uri = Uri.tryParse(url);

      expect(uri, isNotNull);
      expect(uri!.scheme, 'https');
      expect(uri.host, 'github.com');
      expect(
        uri.path,
        startsWith(
          '/tmgbusinessconsultant-stack/'
          'tmg-enterprise-releases/releases/latest/download/',
        ),
      );
      // Safety: never allow HTML markup inside a URL
      expect(url.contains('<'), isFalse);
      expect(url.contains('>'), isFalse);
      expect(url.contains('href'), isFalse);
    }
  });
}
