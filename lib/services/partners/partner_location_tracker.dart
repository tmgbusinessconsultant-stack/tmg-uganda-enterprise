import 'dart:async';

import 'package:geolocator/geolocator.dart';

class PartnerGpsPoint {
  final double lat;
  final double lng;
  final double? speedMps;
  final double? accuracyMeters;
  final DateTime timestamp;

  const PartnerGpsPoint({
    required this.lat,
    required this.lng,
    this.speedMps,
    this.accuracyMeters,
    required this.timestamp,
  });
}

class PartnerLocationTracker {
  StreamSubscription<PartnerGpsPoint>? _sub;
  bool get isTracking => _sub != null;

  /// Starts live GPS tracking. Accepts an optional [customStream] for testing/simulation;
  /// otherwise uses Geolocator device GPS with 15-meter distance filtering.
  Future<bool> startTracking({
    required void Function(PartnerGpsPoint point) onLocation,
    Stream<PartnerGpsPoint>? customStream,
    int distanceFilterMeters = 15,
  }) async {
    await stopTracking();

    if (customStream != null) {
      _sub = customStream.listen(onLocation);
      return true;
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }

      final settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      );

      _sub = Geolocator.getPositionStream(locationSettings: settings)
          .map(
            (pos) => PartnerGpsPoint(
              lat: pos.latitude,
              lng: pos.longitude,
              speedMps: pos.speed,
              accuracyMeters: pos.accuracy,
              timestamp: pos.timestamp,
            ),
          )
          .listen(onLocation);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopTracking() async {
    await _sub?.cancel();
    _sub = null;
  }
}
