// The update check must be quiet when there is nothing newer, and must only
// announce releases GitHub actually publishes.
import 'dart:convert';

import 'package:alex_store/src/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

String release({
  String tag = 'v1.11.0',
  String name = 'Alex Store v1.11.0',
  String url = 'https://github.com/shahzadp/alex-store-app/releases/tag/v1.11.0',
}) =>
    jsonEncode({
      'tag_name': tag,
      'name': name,
      'html_url': url,
      'body': 'Notes',
      'assets': [
        {
          'name': 'alex-store.apk',
          'browser_download_url':
              'https://github.com/shahzadp/alex-store-app/releases/download/$tag/alex-store.apk',
        },
      ],
    });

void main() {
  group('isNewerVersion', () {
    test('compares each dotted part as a number', () {
      expect(isNewerVersion('1.11.0', '1.10.0'), isTrue);
      expect(isNewerVersion('v1.11.0', '1.10.0'), isTrue);
      expect(isNewerVersion('1.10.0', '1.10.0'), isFalse);
      expect(isNewerVersion('1.10', '1.10.0'), isFalse);
      expect(isNewerVersion('1.9.10', '1.10.0'), isFalse);
      expect(isNewerVersion('2.0.0', '1.99.99'), isTrue);
    });

    test('ignores a prerelease suffix for the "is it newer" question', () {
      expect(isNewerVersion('2.0.0-beta.1', '1.10.0'), isTrue);
      expect(isNewerVersion('1.10.0-beta.1', '1.10.0'), isFalse);
    });
  });

  group('parseLatestRelease', () {
    test('reads the tag, page and title', () {
      final info = parseLatestRelease(release());
      expect(info, isNotNull);
      expect(info!.version, '1.11.0');
      expect(info.url, contains('/releases/tag/v1.11.0'));
      expect(info.downloadUrl, contains('/download/v1.11.0/alex-store.apk'));
      expect(info.title, 'Alex Store v1.11.0');
      expect(info.notes, 'Notes');
    });

    test('falls back to the release page when no APK asset exists', () {
      final info = parseLatestRelease(jsonEncode({
        'tag_name': 'v1.11.0',
        'html_url': 'https://github.com/shahzadp/alex-store-app/releases/tag/v1.11.0',
      }));
      expect(info!.downloadUrl, info.url);
    });

    test('rejects junk, a missing tag and a non-https page', () {
      expect(parseLatestRelease('not json'), isNull);
      expect(parseLatestRelease('[]'), isNull);
      expect(parseLatestRelease(jsonEncode({'html_url': 'https://x'})), isNull);
      expect(parseLatestRelease(release(url: 'javascript:alert(1)')), isNull);
    });
  });

  group('UpdateService', () {
    test('returns the release only when it is newer', () async {
      final newer = UpdateService(
        readVersion: () async => '1.10.0',
        fetcher: (_) async => release(),
      );
      expect((await newer.check())?.version, '1.11.0');

      final same = UpdateService(
        readVersion: () async => '1.11.0',
        fetcher: (_) async => release(),
      );
      expect(await same.check(), isNull);
    });

    test('a failed check is silence, not an error', () async {
      final offline = UpdateService(
        readVersion: () async => '1.10.0',
        fetcher: (_) async => throw Exception('offline'),
      );
      expect(await offline.check(), isNull);

      final noVersion = UpdateService(
        readVersion: () async => throw Exception('no package manager'),
        fetcher: (_) async => release(),
      );
      expect(await noVersion.check(), isNull);
    });
  });
}
