/// Precise location for the prefilled WhatsApp delivery note.
///
/// The native side asks for ACCESS_FINE_LOCATION only when the shopper taps a
/// WhatsApp button, then returns its best GPS-first fix. Nothing is appended
/// when permission is denied or no fix arrives in time: the order message goes
/// through unchanged. The shopper still taps Send in WhatsApp, so no location
/// is ever transmitted without their action.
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

class LocationService {
  const LocationService._();

  static const _channel = MethodChannel('alex_store/app');
  static bool _denied = false;

  /// Requests a fresh fix. Returns null when denied, unavailable, or timed out.
  static Future<LocationFix?> current() async {
    if (_denied) return null;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('location');
      if (result == null) return null;
      switch (result['status']) {
        case 'ok':
          final lat = (result['lat'] as num?)?.toDouble();
          final lng = (result['lng'] as num?)?.toDouble();
          if (lat == null || lng == null) return null;
          return LocationFix(
            latitude: lat,
            longitude: lng,
            accuracy: (result['accuracy'] as num?)?.toDouble() ?? 0,
          );
        case 'denied':
          _denied = true;
          return null;
        default:
          return null;
      }
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Appends the location line without touching the product/vendor message.
  static String withLocation(String message, LocationFix fix) =>
      '$message\n${fix.messageLine}';
}
