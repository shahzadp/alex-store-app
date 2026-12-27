// The Buy timing harness logs one parseable line per tap and exposes the same
// numbers in the on-device diagnostics sheet.
import 'package:alex_store/src/services/buy_benchmark.dart';
import 'package:alex_store/src/theme.dart';
import 'package:alex_store/src/widgets/benchmark_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('records a parseable timing line and summary', () {
    BuyBenchmark.start();
    final run = BuyBenchmark.finish(
      locationMs: 842,
      permMs: 12,
      fixMs: 830,
      launchMs: 96,
      accuracy: 4.5,
      shared: true,
      opened: true,
      status: 'direct',
    );

    expect(run.toLogLine(), matches(RegExp(r'^AlexStoreBench\|total=\d+\|location=842\|perm=12\|fix=830\|launch=\d+\|accuracy=4\.5\|shared=1\|opened=1\|status=direct$')));
    expect(BuyBenchmark.history, isNotEmpty);
    expect(BuyBenchmark.summaryText(), contains('Buy button timing'));
    expect(BuyBenchmark.summaryText(), contains('avg'));
    expect(BuyBenchmark.summaryText(), contains(run.toLogLine()));
  });

  testWidgets('the diagnostics sheet shows the timing log', (tester) async {
    BuyBenchmark.start();
    BuyBenchmark.finish(
      locationMs: 120,
      permMs: 0,
      fixMs: 120,
      launchMs: 45,
      accuracy: 6.2,
      shared: true,
      opened: true,
      status: 'direct',
    );

    await tester.pumpWidget(MaterialApp(theme: StoreTheme.dark(), home: Scaffold(
      body: Builder(builder: (context) => ElevatedButton(
        onPressed: () => showBenchmarkSheet(context),
        child: const Text('diagnostics'),
      )),
    )));
    await tester.tap(find.text('diagnostics'));
    await tester.pumpAndSettle();

    expect(find.text('Buy button timing'), findsOneWidget);
    expect(find.textContaining('AlexStoreBench|'), findsOneWidget);
  });
}
