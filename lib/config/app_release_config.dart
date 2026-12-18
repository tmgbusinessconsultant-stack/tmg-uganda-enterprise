class AppReleaseConfig {
  static const String repoSlug = 'tmgbusinessconsultant-stack/tmg-enterprise-releases';
  static const String releasesBaseUrl = 'https://github.com/tmgbusinessconsultant-stack/tmg-enterprise-releases/releases/latest';
  static const String androidApkUrl = '$releasesBaseUrl/download/TMG-Enterprise-Android.apk';
  static const String windowsSetupUrl = '$releasesBaseUrl/download/TMG-Enterprise-Windows-Setup.exe';
  static const String windowsZipUrl = '$releasesBaseUrl/download/TMG-Business-Suite-Windows.zip';

  static const String installedVersion = String.fromEnvironment(
    'TMG_APP_VERSION',
    defaultValue: '5.6.5',
  );
}