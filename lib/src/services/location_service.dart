/// Precise location for the prefilled WhatsApp delivery note.
///
/// The native side asks for ACCESS_FINE_LOCATION only when the shopper taps a
/// WhatsApp button, then returns its best GPS-first fix along with timing
/// breakdowns (permission dialog, GPS acquisition) for the Buy benchmark.
/// Nothing is appended when permission is denied or no fix arrives in time.
library;

import 'package:flutter/services.dart';

class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
  });

  final double latitude;
  final double longitude;

  /// Estimated horizontal accuracy in metres, from the OS.
  final double accuracy;

  String get mapsUrl =>
      'https://maps.google.com/?q=${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';

  String get messageLine => 'Location: $mapsUrl';
}

class LocationResult {
  const LocationResult({
    this.fix,
    required this.status,
    this.permMs = 0,
    this.fixMs = 0,
  });

  final LocationFix? fix;
  final String status;
  final int permMs;
  final int fixMs;

  bool get hasFix => fix != null;
}

class LocationService {
  const LocationService._();

  static const _channel = MethodChannel('alex_store/app');
  static bool _denied = false;

  /// Requests a fresh fix. Returns a [LocationResult] on every path so the
  /// benchmark can record why a tap was slow or had no location.
  static Future<LocationResult> current() async {
    if (_denied) return const LocationResult(status: 'denied-cached');
    try {
      final result =
          await _channel.invokeMapMethod<String, Object?>('location');
      if (result == null) return const LocationResult(status: 'unavailable');
      final permMs = (result['permMs'] as num?)?.toInt() ?? 0;
      final fixMs = (result['fixMs'] as num?)?.toInt() ?? 0;
      final status = result['status'] is String
          ? result['status'] as String
          : 'unavailable';
      if (status == 'ok') {
        final lat = (result['lat'] as num?)?.toDouble();
        final lng = (result['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) {
          return LocationResult(status: 'unavailable', permMs: permMs, fixMs: fixMs);
        }
        return LocationResult(
          status: status,
          permMs: permMs,
          fixMs: fixMs,
          fix: LocationFix(
            latitude: lat,
            longitude: lng,
            accuracy: (result['accuracy'] as num?)?.toDouble() ?? 0,
          ),
        );
      }
      if (status == 'denied') _denied = true;
      return LocationResult(status: status, permMs: permMs, fixMs: fixMs);
    } on MissingPluginException {
      return const LocationResult(status: 'unavailable');
    } on PlatformException {
      return const LocationResult(status: 'unavailable');
    }
  }

  /// Kicks off a silent background fix at app launch so the first Buy tap
  /// hits a warm cache instead of waiting for GPS.
  static Future<void> warm() async {
    try {
      await _channel.invokeMethod<void>('warmLocation');
    } on MissingPluginException {
      // Warmup is best effort; Buy still asks for a fix itself.
    } on PlatformException {
      // Warmup is best effort; Buy still asks for a fix itself.
    }
  }

  /// Appends the location line without touching the product/vendor message.
  static String withLocation(String message, LocationFix fix) =>
      '$message\n${fix.messageLine}';
}
