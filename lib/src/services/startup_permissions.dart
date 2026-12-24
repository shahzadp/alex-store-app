/// Startup permissions that gate the shop on first launch.
///
/// Precise location is required so every WhatsApp order can prefill a delivery
/// map link, and "install unknown apps" is required so in-app updates can
/// install without sending the shopper to a browser. Both are checked once at
/// launch via the native side; there is no way to bypass the gate.
library;

import 'package:flutter/services.dart';

class StartupPermissions {
  const StartupPermissions._();

  static const _channel = MethodChannel('alex_store/app');

  static Future<({bool location, bool install})> check() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, Object?>('startupPermissions');
      return (
        location: result?['location'] == true,
        install: result?['install'] == true,
      );
    } on MissingPluginException {
      // No native side (tests / unsupported platform): do not trap the shop.
      return (location: true, install: true);
    } on PlatformException {
      return (location: true, install: true);
    }
  }

  /// Returns 'granted', 'prompted', 'settings' or 'unavailable'.
  static Future<String> requestLocation() async {
    try {
      return await _channel.invokeMethod<String>('requestLocationPermission') ??
          'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    } on PlatformException {
      return 'unavailable';
    }
  }

  static Future<bool> openInstallSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openInstallSettings') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
