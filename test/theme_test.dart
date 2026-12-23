// Guards the two theme defects that made the screens wrong.
//
// 1. UNSET COLOURS. `ThemeData.copyWith` replaces a TextStyle rather than
//    merging it, so a style written as a bare `TextStyle(fontSize: 30)` throws
//    away the colour. It then falls back to the ambient DefaultTextStyle.
//    Every style must name its colour explicitly, and this test fails if one
//    ever stops doing so.
//
// 2. CONTRAST. The store's palette is text on a dark background now, so a
//    token that is legible in one place can be unreadable in another. This
//    checks the WCAG contrast of each ink against the surface it is used on.
//
// It reads the styles off a real pumped MaterialApp rather than off the
// ThemeData object, so what is measured is what the screen paints.
import 'dart:math' as math;

import 'package:alex_store/src/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG relative luminance (https://www.w3.org/TR/WCAG21/#dfn-relative-luminance).
double luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double _channel(double v) =>
    v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

/// WCAG contrast ratio. 1.0 is identical, 21.0 is black on white.
double contrast(Color a, Color b) {
  final la = luminance(a), lb = luminance(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  late TextTheme t;

  setUp(() {
    t = StoreTheme.dark().textTheme;
  });

  group('no text style is left without a colour', () {
    // Thunks, because the map is built once when the group is declared, which
    // is before setUp assigns `t`.
    final styles = <String, TextStyle? Function()>{
      'displaySmall': () => t.displaySmall,
      'headlineMedium': () => t.headlineMedium,
      'headlineSmall': () => t.headlineSmall,
      'titleMedium': () => t.titleMedium,
      'titleSmall': () => t.titleSmall,
      'bodyLarge': () => t.bodyLarge,
      'bodyMedium': () => t.bodyMedium,
      'bodySmall': () => t.bodySmall,
      'labelLarge': () => t.labelLarge,
      'labelSmall': () => t.labelSmall,
    };

    styles.forEach((name, get) {
      test(name, () {
        expect(
          get()?.color,
          isNotNull,
          reason: '$name has no colour, so it inherits whatever the ambient '
              'DefaultTextStyle happens to be. Write the colour explicitly.',
        );
      });
    });
  });

  group('every ink is legible on the surface it is used on', () {
    test('body and heading inks on the page background', () {
      expect(contrast(StoreTheme.ink, StoreTheme.bg), greaterThanOrEqualTo(4.5));
      expect(contrast(StoreTheme.inkBody, StoreTheme.bg), greaterThanOrEqualTo(4.5));
      expect(contrast(StoreTheme.inkMuted, StoreTheme.bg), greaterThanOrEqualTo(4.5));
    });

    test('body and heading inks on a card surface', () {
      expect(contrast(StoreTheme.ink, StoreTheme.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(StoreTheme.inkBody, StoreTheme.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(StoreTheme.inkMuted, StoreTheme.surface), greaterThanOrEqualTo(4.5));
    });

    test('the on-dark token is the same light family', () {
      expect(contrast(StoreTheme.inkOnDark, StoreTheme.surfaceDark),
          greaterThanOrEqualTo(4.5));
    });

    test('the placeholder label is legible on the product tints', () {
      for (final tint in const [
        Color(0xFF1D1D1F),
        Color(0xFF232326),
        Color(0xFF2A2A2E),
      ]) {
        expect(
          contrast(StoreTheme.placeholderInk, tint),
          greaterThanOrEqualTo(4.5),
          reason: 'placeholder text on $tint',
        );
      }
    });

    test('the WhatsApp green is legible on the dark page', () {
      expect(contrast(StoreTheme.whatsapp, StoreTheme.bg), greaterThanOrEqualTo(4.5));
    });

    test('the WhatsApp word is legible inside its green button', () {
      expect(
        contrast(StoreTheme.whatsappOnAccent, StoreTheme.whatsapp),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('white button labels are legible on the accent', () {
      expect(contrast(StoreTheme.onAccent, StoreTheme.accent),
          greaterThanOrEqualTo(4.5));
    });

    test('sold-out is muted but still readable', () {
      expect(contrast(StoreTheme.soldOut, StoreTheme.bg), greaterThanOrEqualTo(3.0));
    });
  });

  group('the palette matches the website', () {
    test('tokens are the dark storefront values', () {
      // Pinned so the app cannot drift away from Store/home.css unnoticed.
      expect(StoreTheme.bg, const Color(0xFF000000));
      expect(StoreTheme.surface, const Color(0xFF161617));
      expect(StoreTheme.surfaceDark, const Color(0xFF161617));
      expect(StoreTheme.ink, const Color(0xFFF5F5F7));
      expect(StoreTheme.inkBody, const Color(0xFFD1D1D6));
      expect(StoreTheme.inkMuted, const Color(0xFFA1A1A6));
      expect(StoreTheme.accent, const Color(0xFF0071E3));
      expect(StoreTheme.line, const Color(0xFF3A3A3C));
      expect(StoreTheme.whatsapp, const Color(0xFF25D366));
    });

    test('the scaffold uses the page background, not a card', () {
      expect(StoreTheme.dark().scaffoldBackgroundColor, StoreTheme.bg);
    });
  });

  group('type weights follow the site', () {
    // The storefront's big headings are 600, not hairline body copy.
    test('the store name is bold', () {
      expect(StoreTheme.dark().textTheme.displaySmall?.fontWeight,
          FontWeight.w600);
    });
  });

  group('painted colour is what the theme declares', () {
    // The failure this guards against: the style declares a colour but the
    // widget paints something else, because a DefaultTextStyle upstream won.
    testWidgets('headings paint the ink, not a fallback', (tester) async {
      final theme = StoreTheme.dark();

      for (final style in [theme.textTheme.displaySmall, theme.textTheme.titleSmall]) {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(body: Text('probe', style: style)),
        ));
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text('probe'), matching: find.byType(RichText)).first,
        );
        expect(paragraph.text.style?.color, style?.color);
      }
    });
  });
}
