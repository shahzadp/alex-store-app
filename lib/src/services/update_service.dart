/// Checks GitHub Releases for a newer Alex Store build.
///
/// This never installs anything by itself: it shows an in-app banner and posts
/// one system notification for a version that is actually newer than the one
/// installed. Tapping either opens the release page, where the APK lives.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// One newer release, as GitHub describes it.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.url,
    required this.downloadUrl,
    required this.title,
    this.notes = '',
  });

  final String version;

  /// The release page, kept for reference.
  final String url;

  /// The APK asset itself - what the Download button opens. Falls back to
  /// [url] when a release has no APK attached.
  final String downloadUrl;

  final String title;
  final String notes;
}

/// True when [latest] is a later dotted version than [current].
///
/// A leading `v` and any `-prerelease`/`+build` suffix are ignored: this only
/// answers "is the published release newer", not "is it a different channel".
bool isNewerVersion(String latest, String current) {
  List<int> parts(String value) {
    final core = value
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split(RegExp(r'[-+]'))
        .first;
    return core.split('.').map((part) => int.tryParse(part) ?? 0).toList();
  }

  final a = parts(latest);
  final b = parts(current);
  final length = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < length; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Reads the fields this app needs out of GitHub's latest-release JSON.
/// Null for anything that is not a release with a tag and a page URL.
UpdateInfo? parseLatestRelease(String body) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;

  final tag = decoded['tag_name'];
  final url = decoded['html_url'];
  if (tag is! String || url is! String || tag.trim().isEmpty || url.trim().isEmpty) {
    return null;
  }
  if (!url.startsWith('https://')) return null;

  final version = tag.trim().replaceFirst(RegExp(r'^[vV]'), '');

  // The APK asset, not the release page, so the button can start a download.
  String? apkUrl;
  final assets = decoded['assets'];
  if (assets is List) {
    for (final asset in assets) {
      if (asset is! Map || asset['name'] != 'alex-store.apk') continue;
      final download = asset['browser_download_url'];
      if (download is String && download.startsWith('https://')) {
        apkUrl = download;
        break;
      }
    }
  }

  final name = decoded['name'];
  return UpdateInfo(
    version: version,
    url: url,
    downloadUrl: apkUrl ?? url,
    title: name is String && name.trim().isNotEmpty
        ? name.trim()
        : 'Alex Store v$version',
    notes: decoded['body'] is String ? decoded['body'] as String : '',
  );
}

class UpdateService {
  UpdateService({
    Future<String> Function()? readVersion,
    Future<String> Function(Uri uri)? fetcher,
  })  : _readVersion = readVersion ?? _platformVersion,
        _fetcher = fetcher ?? _fetch;

  static const releasesUrl =
      'https://api.github.com/repos/shahzadp/alex-store-app/releases/latest';

  static const _appChannel = MethodChannel('alex_store/app');
  static const _notificationChannel = MethodChannel('alex_store/notifications');

  final Future<String> Function() _readVersion;
  final Future<String> Function(Uri uri) _fetcher;

  /// The newer release, or null when up to date / the check failed.
  ///
  /// A failed check is silence, never an error screen: being offline is not a
  /// reason for the shop to complain.
  Future<UpdateInfo?> check() async {
    try {
      final current = await _readVersion();
      final body = await _fetcher(Uri.parse(releasesUrl));
      final latest = parseLatestRelease(body);
      if (latest == null || !isNewerVersion(latest.version, current)) {
        return null;
      }
      await _notify(latest);
      return latest;
    } catch (_) {
      return null;
    }
  }

  static Future<String> _platformVersion() async {
    try {
      return await _appChannel.invokeMethod<String>('versionName') ?? '0.0.0';
    } on MissingPluginException {
      return '0.0.0';
    } on PlatformException {
      return '0.0.0';
    }
  }

  static Future<String> _fetch(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri);
      request.headers
        ..set('User-Agent', 'AlexStoreApp')
        ..set('Accept', 'application/vnd.github+json');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('GitHub answered ${response.statusCode}');
      }
      return await response.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }

  /// One system notification per version; the native side remembers which
  /// version it already announced.
  static Future<void> _notify(UpdateInfo info) async {
    try {
      await _notificationChannel.invokeMethod<bool>('showUpdate', {
        'version': info.version,
        'url': info.downloadUrl,
        'title': info.title,
      });
    } catch (_) {
      // A test host, a desktop platform or a denied notification permission:
      // the in-app banner is still the part that must work.
    }
  }
}
