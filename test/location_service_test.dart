// The Buy button asks for a precise, opt-in fix and appends a Google Maps link
// to the exact message built by the product/vendor routing. Denied or slow
// fixes must leave the order message untouched.
import 'package:alex_store/src/services/launcher.dart';
import 'package:alex_store/src/services/location_service.dart';
import 'package:alex_store/src/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _FakeLauncher extends UrlLauncherPlatform {
  final launched = <String>[];
  bool opens = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return opens;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('alex_store/app');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('appends a precise Google Maps link to the plain message', () {
    final fix = LocationFix(latitude: 31.520369, longitude: 74.358747, accuracy: 4.5);
    expect(
      LocationService.withLocation('Assalam-o-Alaikum, I want to order Roti', fix),
      'Assalam-o-Alaikum, I want to order Roti\n'
      'Location: https://maps.google.com/?q=31.520369,74.358747',
    );
  });

  testWidgets('Buy opens WhatsApp with the location on both link paths',
      (tester) async {
    final platform = _FakeLauncher();
    UrlLauncherPlatform.instance = platform;
    var called = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'location');
      called++;
      return {
        'status': 'ok',
        'lat': 31.520369,
        'lng': 74.358747,
        'accuracy': 4.5,
      };
    });

    await tester.pumpWidget(MaterialApp(
      theme: StoreTheme.dark(),
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => openWhatsApp(
              context: context,
              number: '923288304524',
              message: 'Assalam-o-Alaikum, I want to order Roti',
            ),
            child: const Text('buy'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(called, 1);
    expect(platform.launched, hasLength(1));
    final url = Uri.parse(platform.launched.single);
    expect(url.queryParameters['text'], contains('Assalam-o-Alaikum, I want to order Roti'));
    expect(url.queryParameters['text'],
        contains('Location: https://maps.google.com/?q=31.520369,74.358747'));
  });

  testWidgets('a denied fix leaves the message untouched and does not nag again',
      (tester) async {
    final platform = _FakeLauncher();
    UrlLauncherPlatform.instance = platform;
    var called = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'location') called++;
      return {'status': 'denied'};
    });

    Widget host(BuildContext context) => ElevatedButton(
          onPressed: () => openWhatsApp(
            context: context,
            number: '923288304524',
            message: 'Plain order',
          ),
          child: const Text('buy'),
        );

    await tester.pumpWidget(MaterialApp(
      theme: StoreTheme.dark(),
      home: Scaffold(body: Builder(builder: host)),
    ));
    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();

    expect(called, 1);
    expect(platform.launched, hasLength(2));
    for (final link in platform.launched) {
      expect(Uri.parse(link).queryParameters['text'], 'Plain order');
    }
  });
}
