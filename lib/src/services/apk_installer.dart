/// In-app update download and install.
///
/// The APK is fetched into the app's own cache, handed to the Android package
/// installer through a FileProvider, and deleted afterwards - either when the
/// app resumes after a cancelled install, or on the next launch of the
/// installed version. Nothing is left behind for the system to count as app
/// data.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'update_service.dart';

enum ApkInstallResult { started, permission, missing, unavailable }

class ApkInstaller {
  const ApkInstaller._();

  static const _channel = MethodChannel('alex_store/app');

  static Future<Directory> _updateDir() async {
    final cache = await getTemporaryDirectory();
    final dir = Directory('${cache.path}${Platform.pathSeparator}updates');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Downloads the release APK, reporting 0..1 while the server sends a size.
  static Future<File> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    HttpClient? client,
  }) async {
    final ownsClient = client == null;
    client ??= HttpClient()..connectionTimeout = const Duration(seconds: 15);
    final dir = await _updateDir();
    final safeVersion = info.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final file = File(
      '${dir.path}${Platform.pathSeparator}alex-store-$safeVersion.apk',
    );

    try {
      final request = await client.getUrl(Uri.parse(info.downloadUrl));
      request.headers.set('User-Agent', 'AlexStoreApp');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('Download answered ${response.statusCode}');
      }

      final total = response.contentLength;
      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
      } finally {
        await sink.close();
      }
      onProgress?.call(1);
      return file;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      if (ownsClient) client.close(force: true);
    }
  }

  /// Opens the system installer for [file].
  static Future<ApkInstallResult> install(File file) async {
    try {
      final result =
          await _channel.invokeMethod<String>('installApk', {'path': file.path});
      return switch (result) {
        'started' => ApkInstallResult.started,
        'permission' => ApkInstallResult.permission,
        'missing' => ApkInstallResult.missing,
        _ => ApkInstallResult.unavailable,
      };
    } on MissingPluginException {
      return ApkInstallResult.unavailable;
    } on PlatformException {
      return ApkInstallResult.unavailable;
    }
  }

  /// Deletes every downloaded APK. Called on launch and when the installer
  /// returns without replacing the app, so cancelled updates do not pile up.
  static Future<void> clear() async {
    try {
      final cache = await getTemporaryDirectory();
      final dir = Directory('${cache.path}${Platform.pathSeparator}updates');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // Cleanup is best effort; it must never break the shop.
    }
  }
}
