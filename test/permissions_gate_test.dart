// First launch requires both precise location and install-unknown-apps before
// the shop opens, and re-checks after the shopper returns from Settings.
import 'package:alex_store/src/widgets/permissions_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('alex_store/app');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  // Pumped as the root widget, exactly as main() does. A Scaffold outside a
  // MaterialApp crashes on its first frame and leaves a blank window.
  Widget gate() => const PermissionsGate(
        child: MaterialApp(home: Center(child: Text('shop open'))),
      );

  testWidgets('blocks the shop until both permissions are granted',
      (tester) async {
    var location = false;
    var install = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'startupPermissions':
          return {'location': location, 'install': install};
        case 'requestLocationPermission':
          location = true;
          return 'granted';
        case 'openInstallSettings':
          install = true;
          return true;
        default:
          return null;
      }
    });

    await tester.pumpWidget(gate());
    await tester.pumpAndSettle();
    expect(find.text('shop open'), findsNothing);
    expect(find.text('Before you shop'), findsOneWidget);
    expect(find.text('Allow precise location'), findsOneWidget);
    expect(find.text('Allow updates in settings'), findsOneWidget);

    await tester.ensureVisible(find.text('Allow precise location'));
    await tester.tap(find.text('Allow precise location'));
    await tester.pumpAndSettle();
    expect(find.text('Allow precise location'), findsNothing);
    expect(find.text('Allow updates in settings'), findsOneWidget);
    expect(find.text('shop open'), findsNothing);

    await tester.ensureVisible(find.text('Allow updates in settings'));
    await tester.tap(find.text('Allow updates in settings'));
    await tester.pumpAndSettle();
    expect(find.text('shop open'), findsOneWidget);
  });

  testWidgets('opens straight into the shop when already granted',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'startupPermissions') {
        return {'location': true, 'install': true};
      }
      return null;
    });

    await tester.pumpWidget(gate());
    await tester.pumpAndSettle();
    expect(find.text('shop open'), findsOneWidget);
    expect(find.text('Before you shop'), findsNothing);
  });
}
