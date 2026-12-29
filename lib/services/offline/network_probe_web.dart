import 'dart:js_interop';

@JS('navigator.onLine')
external bool get _navigatorOnLine;

@JS('window.addEventListener')
external void _addWindowListener(String event, JSFunction handler);

Future<bool> probeDeviceOnline() async {
  try {
    return _navigatorOnLine;
  } catch (_) {
    return false;
  }
}

bool _listenersAttached = false;

void attachConnectivityListeners({
  required void Function(bool isOnline) onStatusChanged,
}) {
  if (_listenersAttached) return;
  _listenersAttached = true;
  _addWindowListener('online', (() => onStatusChanged(true)).toJS);
  _addWindowListener('offline', (() => onStatusChanged(false)).toJS);
}
