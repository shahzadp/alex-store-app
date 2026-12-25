// Home shows 2 columns of 6 (12 products) per page, adding pages 1, 2, 3...
// automatically as the catalog grows.
import 'dart:convert';

import 'package:alex_store/src/catalog_scope.dart';
import 'package:alex_store/src/screens/home_screen.dart';
import 'package:alex_store/src/services/catalog_service.dart';
import 'package:alex_store/src/services/search_engine.dart';
import 'package:alex_store/src/theme.dart';
import 'package:alex_store/src/widgets/product_card.dart';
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
  Future<void> loadIndex(List<ProductVector> products,
          {required String catalogModel}) async {}
  @override
  Future<List<SearchHit>> search(String query, {int limit = 10}) async =>
      const [];
  @override
  void clearIndex() {}
}

String _catalogWith(int count) => jsonEncode({
      'generated_at': '2026-12-26T00:00:00.000Z',
      'store': {'name': 'Alex Store', 'whatsapp': '923288304524'},
      'products': [
        for (var i = 1; i <= count; i++)
          {
            'slug': 'item-$i',
            'name': 'Item ${i.toString().padLeft(2, '0')}',
            'category': 'Kitchen',
            'vendor': 'Sikander Mughal',
            'price_cents': 100000,
            'in_stock': true,
            'description': 'A plain description.',
            'details': '',
            'specs': <String, String>{},
            'image_url': null,
            'tint': null,
          }
      ],
      'collections': <dynamic>[],
      'vendors': <dynamic>[],
      'search_model': 'ternlight/base@0.1.1',
    });

Future<CatalogService> _service(int count) async {
  final service = CatalogService(
    engine: _NoopEngine(),
    url: 'https://example.test/catalog.json',
    readCache: () async => null,
    writeCache: (_) async {},
    fetcher: (_, __) async => _catalogWith(count),
  );
  await service.load();
  return service;
}

Future<void> _pump(WidgetTester tester, CatalogService service) async {
  await tester.pumpWidget(CatalogScope(
    service: service,
    child: MaterialApp(theme: StoreTheme.dark(), home: const HomeScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  // A tall viewport builds every Home sliver so page controls below the grid
  // are present without manually scrolling the CustomScrollView in the test.
  void tallView(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('adds pages 1, 2, 3 with at most 12 products each',
      (tester) async {
    tallView(tester);
    await _pump(tester, await _service(27));

    // Only the Home grid has 12 cards; RecentlyViewed is empty.
    expect(find.byType(ProductCard), findsNWidgets(12));
    expect(find.text('Page 1 of 3'), findsOneWidget);
    expect(find.text('1-12 of 27'), findsOneWidget);
    expect(find.text('Item 01'), findsWidgets);
    expect(find.text('Item 13'), findsNothing);

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductCard), findsNWidgets(12));
    expect(find.text('Page 2 of 3'), findsOneWidget);
    expect(find.text('13-24 of 27'), findsOneWidget);
    expect(find.text('Item 13'), findsWidgets);
    expect(find.text('Item 01'), findsNothing);

    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductCard), findsNWidgets(3));
    expect(find.text('Page 3 of 3'), findsOneWidget);
    expect(find.text('25-27 of 27'), findsOneWidget);
    expect(find.text('Item 27'), findsWidgets);
  });

  testWidgets('no page controls when the catalog fits one page',
      (tester) async {
    tallView(tester);
    await _pump(tester, await _service(12));

    expect(find.byType(ProductCard), findsNWidgets(12));
    expect(find.text('Page 1 of 1'), findsNothing);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('exactly two columns on the Home grid', (tester) async {
    tallView(tester);
    await _pump(tester, await _service(14));

    final grid = tester.widget<GridView>(find.byType(GridView).first);
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
  });
}
