/// Lightweight timing for the Buy tap -> WhatsApp launch path.
///
/// Every tap logs one compact `AlexStoreBench|...` line via [debugPrint], so
/// `adb logcat` and `scripts/benchmark-collect.mjs` can aggregate real numbers.
/// The last 30 runs are also kept in memory for the on-device diagnostics
/// sheet (long-press "Alex Store" on Home). No network, no extra permissions.
library;

import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

class BuyBenchmarkRun {
  const BuyBenchmarkRun({
    required this.totalMs,
    required this.locationMs,
    required this.permMs,
    required this.fixMs,
    required this.launchMs,
    this.accuracy,
    required this.shared,
    required this.opened,
    required this.status,
    required this.at,
  });

  final int totalMs;
  final int locationMs;
  final int permMs;
  final int fixMs;
  final int launchMs;
  final double? accuracy;
  final bool shared;
  final bool opened;
  final String status;
  final DateTime at;

  String toLogLine() =>
      'AlexStoreBench|total=$totalMs|location=$locationMs|perm=$permMs|'
      'fix=$fixMs|launch=$launchMs|accuracy=${accuracy?.toStringAsFixed(1) ?? "-"}'
      '|shared=${shared ? 1 : 0}|opened=${opened ? 1 : 0}|status=$status';
}

class BuyBenchmark {
  const BuyBenchmark._();

  static const int maxRuns = 30;
  static final List<BuyBenchmarkRun> _history = [];
  static final Stopwatch _watch = Stopwatch();

  static List<BuyBenchmarkRun> get history => List.unmodifiable(_history);

  static void start() {
    _watch
      ..reset()
      ..start();
    developer.Timeline.startSync('AlexStoreBuy');
  }

  static BuyBenchmarkRun finish({
    required int locationMs,
    required int permMs,
    required int fixMs,
    required int launchMs,
    double? accuracy,
    required bool shared,
    required bool opened,
    required String status,
  }) {
    _watch.stop();
    developer.Timeline.finishSync();
    final run = BuyBenchmarkRun(
      totalMs: _watch.elapsedMilliseconds,
      locationMs: locationMs,
      permMs: permMs,
      fixMs: fixMs,
      launchMs: launchMs,
      accuracy: accuracy,
      shared: shared,
      opened: opened,
      status: status,
      at: DateTime.now(),
    );
    _history.add(run);
    if (_history.length > maxRuns) _history.removeAt(0);
    debugPrint(run.toLogLine());
    return run;
  }

  /// Plain-text summary for the diagnostics sheet / clipboard export.
  static String summaryText() {
    if (_history.isEmpty) return 'No Buy taps recorded yet.';
    String stat(List<int> values, String name) {
      final sorted = [...values]..sort();
      final avg = (values.reduce((a, b) => a + b) / values.length).round();
      final p50 = sorted[sorted.length ~/ 2];
      final p95 = sorted[((sorted.length - 1) * 0.95).round()];
      return '$name avg ${avg}ms  p50 ${p50}ms  p95 ${p95}ms  max ${sorted.last}ms';
    }

    return [
      'Buy button timing (${_history.length} runs)',
      stat(_history.map((r) => r.totalMs).toList(), 'total '),
      stat(_history.map((r) => r.locationMs).toList(), 'loc   '),
      stat(_history.map((r) => r.launchMs).toList(), 'launch'),
      ..._history
          .reversed
          .map((r) => '${r.at.toIso8601String().substring(11, 19)} ${r.toLogLine()}'),
    ].join('\n');
  }
}
