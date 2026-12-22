// The home hero shows the vendors, not Search/Browse buttons.
//
// One tap is the door to a vendor's page; the name is deliberately not printed
// under every face, so a long press is what reveals it.
import 'dart:convert';

import 'package:alex_store/src/catalog_scope.dart';
import 'package:alex_store/src/screens/home_screen.dart';
import 'package:alex_store/src/screens/vendor_screen.dart';
import 'package:alex_store/src/services/catalog_service.dart';
import 'package:alex_store/src/services/search_engine.dart';
import 'package:alex_store/src/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoopEngine implements SearchEngine {
  @override
  String get model => 'ternlight/base@0.1.1';

  @override
  bool get isReady => false;

  @override
  Future<void> warmUp() async {}

  @override
  Future<void> loadIndex(
    List<ProductVector> products, {
    required String catalogModel,
  }) async {}

  @override
  Future<List<SearchHit>> search(String query, {int limit = 10}) async =>
      const [];

  @override
  void clearIndex() {}
}

String _catalogJson() => jsonEncode({
      'generated_at': '2026-10-16T00:00:00.000Z',
      'store': {'name': 'Alex Store', 'whatsapp': '923288304524'},
      'products': [
        {
          'slug': 'samosa',
          'name': 'Samosa',
          'category': 'Food & Drinks',
          'vendor': 'Mughal Pakwan',
          'price_cents': 5000,
          'in_stock': true,
          'description': 'Crisp and hot.',
          'details': '',
          'specs': <String, String>{},
          'image_url': null,
          'tint': null,
        },
      ],
      'collections': <dynamic>[],
      'vendors': [
        {
          'name': 'Mughal Pakwan',
          'description': 'Frozen Foods',
          'image_url': null,
          'whatsapp': '923707293980',
          'link_url': 'https://www.tiktok.com/@mughal.pakwan.fro',
        },
        {
          'name': 'Sikander Mughal',
          'description': 'Founder & CEO of Alex Store',
          'image_url': null,
          'whatsapp': '923288304524',
        },
      ],
      'search_model': 'ternlight/base@0.1.1',
    });

Future<CatalogService> _loadedService() async {
  final service = CatalogService(
    engine: _NoopEngine(),
    url: 'https://example.test/catalog.json',
    readCache: () async => null,
    writeCache: (_) async {},
    fetcher: (_, __) async => _catalogJson(),
  );
  await service.load();
  return service;
}

Future<void> _pumpHome(WidgetTester tester, CatalogService service) async {
  // The scope sits above MaterialApp, as it does in main.dart, so a pushed
  // route (the vendor page) still sees it.
  await tester.pumpWidget(CatalogScope(
    service: service,
    child: MaterialApp(
      theme: StoreTheme.light(),
      home: const HomeScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the hero shows a vendor tile instead of Search/Browse',
      (tester) async {
    await _pumpHome(tester, await _loadedService());

    expect(find.text('SHOP BY VENDOR'), findsOneWidget);
    expect(find.text('Search'), findsNothing);
    expect(find.text('Browse'), findsNothing);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('a vendor tile opens that vendor page', (tester) async {
    await _pumpHome(tester, await _loadedService());

    await tester.tap(find.byTooltip('Mughal Pakwan'));
    await tester.pumpAndSettle();

    expect(find.byType(VendorScreen), findsOneWidget);
  });

  testWidgets('a long press is what reveals the vendor name', (tester) async {
    await _pumpHome(tester, await _loadedService());

    final tooltip = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .firstWhere((t) => t.message == 'Mughal Pakwan');
    expect(tooltip.triggerMode, TooltipTriggerMode.longPress);
  });
}
