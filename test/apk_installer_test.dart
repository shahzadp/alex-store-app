import 'dart:convert';
import 'dart:io';

import 'package:alex_store/src/services/apk_installer.dart';
import 'package:alex_store/src/services/update_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('downloads an APK into the cache and clear() removes it', () async {
    // flutter_test replaces HttpOverrides with a stub that answers 400. This
    // test talks to a local loopback server, so restore the real HttpClient.
    final previousOverride = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousOverride);

    final tempDir = await Directory.systemTemp.createTemp('alex-update-test-');
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (call) async {
      if (call.method == 'getTemporaryDirectory') return tempDir.path;
      return null;
    });
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final payload = utf8.encode('fake apk bytes for cleanup test');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response
        ..statusCode = 200
        ..contentLength = payload.length
        ..add(payload);
      await request.response.close();
    });

    final progress = <double>[];
    final downloaded = await ApkInstaller.download(
      UpdateInfo(
        version: '1.99.0',
        url: 'https://example.test/release',
        downloadUrl:
            'http://${server.address.host}:${server.port}/alex-store.apk',
        title: 'Alex Store v1.99.0',
      ),
      onProgress: progress.add,
    );
    expect(await downloaded.readAsBytes(), payload);
    expect(progress.last, 1.0);

    await ApkInstaller.clear();
    expect(await downloaded.exists(), isFalse);
  });

  test('maps native install results', () async {
    const channel = MethodChannel('alex_store/app');
    var reply = 'started';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'installApk');
      return reply;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    final dummy = File('${Directory.current.path}/alex-store-test.apk');
    expect(await ApkInstaller.install(dummy), ApkInstallResult.started);
    reply = 'permission';
    expect(await ApkInstaller.install(dummy), ApkInstallResult.permission);
    reply = 'unavailable';
    expect(await ApkInstaller.install(dummy), ApkInstallResult.unavailable);
  });
}
