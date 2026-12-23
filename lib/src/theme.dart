/// Visual language.
///
/// These are the site's own tokens, copied from `Store/styles.css` so the app
/// and the website are the same store rather than two things that resemble
/// each other. Changing a value here means changing it there.
///
/// # Every text style carries an explicit colour
///
/// An earlier version declared `displaySmall`, `headlineSmall`, `titleMedium`
/// and `titleSmall` with no `color`. `ThemeData.copyWith` REPLACES a style
/// rather than merging it, so writing a bare `TextStyle(fontSize: 30)` discards
/// the colour that `.apply(bodyColor:, displayColor:)` had just put there. The
/// style then falls back to whatever the ambient `DefaultTextStyle` happens to
/// be, which is not something a reader of this file can predict — and which
/// rendered the hero heading in body-copy grey instead of near-black. Every
/// style below therefore names its colour, and `theme_test.dart` fails if one
/// is ever left unset.
///
/// The weights follow the site too: `styles.css` sets `h1, h2 { font-weight:
/// 600 }`, so `displaySmall` is 600 rather than the hairline 400 it used to
/// be. The store name is the app's `<h1>` and should not read as body copy.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class StoreTheme {
  const StoreTheme._();

  // ── Surfaces and ink ─────────────────────────────────────────────────────
  // Verbatim from styles.css. These are the names that file uses, so the two
  // stay greppable against each other.
  // The storefront's dark palette: black page, graphite cards, off-white
  // type, Alex blue for controls and WhatsApp green for the one purchase path.
  static const bg = Color(0xFF000000);
  static const surfaceDark = Color(0xFF161617);
  static const surface = Color(0xFF161617);
  static const ink = Color(0xFFF5F5F7);
  static const inkBody = Color(0xFFD1D1D6);
  static const inkMuted = Color(0xFFA1A1A6);
  static const inkAccent = Color(0xFF2997FF);
  static const line = Color(0xFF3A3A3C);
  static const accent = Color(0xFF0071E3);

  /// Text and icons on the accent. Pure white, because the near-white `ink`
  /// falls just under 4.5:1 on this blue.
  static const onAccent = Color(0xFFFFFFFF);

  static const error = Color(0xFFFF6B6B);

  // Vendor check marks. Gold is the shop itself; blue is a trusted partner,
  // the same two tiers the admin can set.
  static const verifiedGold = Color(0xFFD4A017);
  static const verifiedBlue = Color(0xFF1D9BF0);

  // Ink for use ON the dark surface: now the same light family as `ink`.
  static const inkOnDark = Color(0xFFF5F5F7);
  static const inkOnDarkMuted = Color(0xFFA1A1A6);

  // WhatsApp green, legible on black and used for every WhatsApp action.
  static const whatsapp = Color(0xFF25D366);

  /// The word "WhatsApp" inside a green `.btn-solid`, where the label is the
  /// button's own dark ink rather than another green.
  static const whatsappOnAccent = Color(0xFF04210F);

  /// Reserved for sold-out. Never a button colour.
  static const soldOut = Color(0xFF8E8E93);

  /// Placeholder label colour on the dark product tints.
  static const placeholderInk = Color(0xFFD1D1D6);

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        onPrimary: onAccent,
        secondary: whatsapp,
        onSecondary: bg,
        surface: surface,
        onSurface: ink,
        error: error,
        outline: line,
      ),
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
      // NOTE: no `.apply(bodyColor:, displayColor:)`. It works, but `copyWith`
      // below replaces the styles anyway, so the only thing it buys is a
      // false sense that colours are handled. They are set explicitly instead.
      textTheme: base.textTheme.copyWith(
        displaySmall: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -0.4, color: ink),
        headlineMedium: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: -0.3, color: ink),
        headlineSmall: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.25, letterSpacing: -0.2, color: ink),
        titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, color: ink),
        titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.35, color: ink),
        bodyLarge: const TextStyle(fontSize: 15, height: 1.5, color: ink),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.5, color: inkBody),
        bodySmall: const TextStyle(fontSize: 12.5, height: 1.45, color: inkMuted),
        labelLarge: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0.2, color: ink),
        labelSmall: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.8, color: inkMuted),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        // Depth appears only once the page is scrollable underneath, which is
        // what tells the shopper that the title is pinned and the content is
        // moving. `scrolledUnderElevation: 0` left the app bar permanently
        // flush, which reads as a static header rather than a sticky one.
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Color(0x99000000),
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink, letterSpacing: -0.2),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: inkAccent,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: line),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: accent.withValues(alpha: 0.22),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: surfaceDark,
        contentTextStyle: TextStyle(color: ink),
        actionTextColor: inkAccent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(color: inkMuted, fontSize: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: ink, width: 1.4),
        ),
      ),
    );
  }

  // ── Product card geometry ────────────────────────────────────────────────
  //
  // These exist so ProductGrid can DERIVE its cell height instead of guessing
  // one with a hard-coded `childAspectRatio`. The name and description slots
  // are fixed height, so the card's total height is a function of the cell
  // width alone — which means the grid can compute the exact aspect ratio that
  // fits, and a card can never overflow its slot and collide with its
  // neighbours.

  /// Image aspect within a card. Square, matching the shop grid.
  static const cardImageAspect = 1.0;

  static const cardVerticalPadding = 18.0;
  static const cardGapImage = 12.0;
  static const cardGapName = 4.0;
  static const cardGapDescription = 10.0;
  static const cardGapPrice = 4.0;

  /// The price and its WhatsApp label stack on two lines. On one line they
  /// overflowed a two-column cell by 134px, because "Order on WhatsApp" is
  /// wider than half a phone.
  static const priceRowHeight = 38.0;

  static const cardGap = 18.0;

  /// Line reserved for a product name on a card.
  ///
  /// MEMORY.md §3: "Grid uniformity is enforced by CSS, not discipline" — the
  /// web reserves two lines for the name and three for the description, and
  /// pins the price to the bottom with `margin-top: auto`. The equivalent here
  /// is a fixed-height box: a card's contents can never change the row height,
  /// however long the text is.
  static const nameLines = 2;
  static const descriptionLines = 3;
  static const nameLineHeight = 22.0;
  static const descriptionLineHeight = 20.0;
  static const nameHeight = nameLines * nameLineHeight;
  static const descriptionHeight = descriptionLines * descriptionLineHeight;

  // ── Shape ───────────────────────────────────────────────────────────────────
  //
  // One radius scale, used everywhere. An app reads as considered when every
  // corner is a deliberate number from the same set; it reads as improvised when
  // each widget invents its own (this file previously had `3` on the filter
  // chips, `4` on buttons, `2` on inputs and nothing on the image tiles — four
  // different radii for the same page).

  /// Small controls: chips, icon buttons, inputs.
  static const radiusSm = 6.0;

  /// Buttons and cards.
  static const radiusMd = 10.0;

  /// Image tiles and sheets.
  static const radiusLg = 14.0;

  static const rSm = BorderRadius.all(Radius.circular(radiusSm));
  static const rMd = BorderRadius.all(Radius.circular(radiusMd));
  static const rLg = BorderRadius.all(Radius.circular(radiusLg));

  // ── Spacing ─────────────────────────────────────────────────────────────────
  //
  // A 4pt grid. Screen margins and the gaps between sections come from here so
  // the vertical rhythm is the same on every screen.

  static const spaceXs = 4.0;
  static const spaceSm = 8.0;
  static const spaceMd = 12.0;
  static const spaceLg = 16.0;
  static const spaceXl = 24.0;
  static const spaceXxl = 32.0;

  /// Screen edge. 20 rather than the Material default 16: the site's own
  /// gutters are 20px and the two should read as the same layout.
  static const screenEdge = 20.0;

  // ── Elevation ───────────────────────────────────────────────────────────────
  //
  // Two levels, and no more. A shop that only ever shows a hard edge looks
  // flat in the literal sense; one that puts a shadow on every surface looks
  // noisy. Depth is reserved for things that genuinely float.

  static const shadowSm = <BoxShadow>[
    BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2)),
  ];
  static const shadowMd = <BoxShadow>[
    BoxShadow(color: Color(0x99000000), blurRadius: 20, offset: Offset(0, 6)),
  ];

  // ── Motion ──────────────────────────────────────────────────────────────────
  //
  // Durations for the two transitions that appear throughout. Slow enough to
  // see, fast enough not to wait.

  static const durationFast = Duration(milliseconds: 140);
  static const durationMed = Duration(milliseconds: 240);

  static const curveStandard = Curves.easeOutCubic;

  /// Bottom inset that clears the system navigation bar.
  ///
  /// This is the "three-button navigation area" problem: on gesture-nav
  /// devices the inset is a few dp and nothing looks wrong, but with the
  /// three-button bar it is around 48dp, and any hard-coded bottom padding
  /// smaller than that leaves the last card or footer line sitting underneath
  /// the bar. It looked fine in the emulator and was unusable on the handset.
  ///
  /// `viewPadding` rather than `padding`: `Scaffold` strips `padding.bottom`
  /// from its body once it has consumed that area for a `bottomNavigationBar`,
  /// so on the product screen — which does have one — `padding.bottom` is 0 and
  /// the real inset has to come from `viewPadding`.
  static double bottomSafeInset(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).bottom;
}