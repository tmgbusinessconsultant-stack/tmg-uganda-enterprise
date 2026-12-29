import 'dart:io';

Future<bool> probeDeviceOnline() async {
  try {
    final lookup = await InternetAddress.lookup('googleapis.com')
        .timeout(const Duration(seconds: 3));
    return lookup.isNotEmpty && lookup.first.rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}

void attachConnectivityListeners({
  required void Function(bool isOnline) onStatusChanged,
}) {}
