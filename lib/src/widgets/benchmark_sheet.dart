/// On-device Buy timing diagnostics.
///
/// Long-press the store name on Home to open this sheet. It reads the same
/// measurements that `scripts/benchmark-collect.mjs` parses from logcat, so
/// timing can be inspected on a phone without a USB cable.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/buy_benchmark.dart';
import '../theme.dart';

Future<void> showBenchmarkSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: StoreTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Buy button timing',
                    style: TextStyle(
                      color: StoreTheme.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: BuyBenchmark.summaryText()),
                    );
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(content: Text('Copied timing log')),
                      );
                  },
                  child: const Text('Copy'),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: StoreTheme.inkMuted,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap Buy to record a run. Also logged as AlexStoreBench in logcat.',
              style: TextStyle(color: StoreTheme.inkMuted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: SingleChildScrollView(
                child: SelectableText(
                  BuyBenchmark.summaryText(),
                  style: const TextStyle(
                    color: StoreTheme.inkBody,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    ),
  );
}
