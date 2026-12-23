/// Product image, with the placeholder the store uses while photographs are
/// missing.
///
/// # This placeholder is the product image, not a fallback
///
/// Every `image_url` in `catalog.json` at the time of the Flutter rewrite was
/// null (MEMORY.md §6, open work), so this is what a shopper saw for every
/// product. Photographs have since landed, but the placeholder stayed as the
/// graceful path when a URL fails or is absent — and as the loading surface.
///
/// The treatment (unchanged since the rewrite): a soft two-stop tint, the name
/// set properly rather than dumped in the middle, and a corner radius from the
/// shared scale. No invented imagery, no fake photography, no icon pretending
/// to be a picture — MEMORY.md §4 only allows what is verifiable.
///
/// # Photographs load through a disk cache
///
/// `CachedNetworkImage` keeps fetched photographs on disk, so a warm launch
/// paints them immediately instead of re-downloading ~70 KB apiece on every
/// open. See MEMORY.md §7 for why the app refetches otherwise.
library;

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../theme.dart';

/// Three tints cycle through the catalog. They come from the data, not from
/// here — this only supplies the fallback for a product with no tint at all.
/// These are the site's `--tint-1/2/3` values (styles.css:31-33).
const _fallbackTints = <Color>[Color(0xFF1D1D1F), Color(0xFF232326), Color(0xFF2A2A2E)];

Color tintOrFallback(String? tint, int seed) {
  final base = _fallbackTints[seed % _fallbackTints.length];
  if (tint != null && tint.isNotEmpty) {
    final parsed = parseTint(tint);
    // The catalog's tints are pastels from the old light theme. Keep a hint
    // of the product's hue, but never let one paint a purple-white block on
    // the dark storefront.
    if (parsed != null) {
      return Color.alphaBlend(parsed.withValues(alpha: 0.12), base);
    }
  }
  return base;
}

/// Parse `#RGB`, `#RRGGBB` or `#AARRGGBB`. Returns null for anything else
/// rather than throwing — a bad colour in the catalog should cost one product
/// its tint, not the whole screen.
Color? parseTint(String value) {
  var hex = value.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join('');
  }
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  final n = int.tryParse(hex, radix: 16);
  return n == null ? null : Color(n);
}

/// The curve of a shared image: quick take-off, long settle. A spring's shape
/// without the visible overshoot, which on an image that grows to full width
/// reads as a wobble rather than as momentum.
const _heroCurve = Cubic(0.22, 1, 0.36, 1);

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.imageUrl,
    required this.tint,
    required this.label,
    this.seed = 0,
    this.aspectRatio = 1,
    this.borderRadius = StoreTheme.rMd,
    this.heroTag,
    this.fadeInDuration = const Duration(milliseconds: 90),
  });

  final String? imageUrl;
  final String? tint;
  final String label;
  final int seed;
  final double aspectRatio;
  final BorderRadius borderRadius;

  /// How long a freshly fetched photograph takes to appear. The product page
  /// passes zero: its image flew in on a Hero, so a second fade after landing
  /// is the delay the shopper sees as lag.
  final Duration fadeInDuration;

  /// When set, the image is shared with the one on the product card, so
  /// pushing the product screen flies the tile from the grid into place rather
  /// than cutting to a new screen. Amazon, Shopify and Airbnb all do this; it
  /// is the single cheapest "this app was built properly" signal there is.
  ///
  /// Both images must use the same tag and the same `tint`, or the hero has
  /// nowhere to fly from and Flutter falls back to a plain cross-fade.
  final String? heroTag;

  Widget _frame(BuildContext context, Widget child) {
    if (heroTag == null) return child;
    return Hero(
      tag: heroTag!,
      curve: _heroCurve,
      transitionOnUserGestures: true,
      // The two ends are different shapes (a square tile, a 1.25 page image),
      // so the default shuttle would carry the destination's layout through
      // the flight and visibly stretch it. A plain cover-cropped image fills
      // whatever rectangle the Hero is at, and the photograph never distorts.
      flightShuttleBuilder: _flightShuttle,
      child: child,
    );
  }

  Widget _flightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    final url = imageUrl;
    return ClipRRect(
      borderRadius: borderRadius,
      child: url == null || url.isEmpty
          ? ColoredBox(color: tintOrFallback(tint, seed))
          : Image(
              // The same provider and decode width as the card, so the flight
              // reads from the in-memory image instead of starting a fetch.
              image: CachedNetworkImageProvider(url, maxWidth: 640),
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url != null && url.isNotEmpty) {
      return _frame(
        context,
        ClipRRect(
          borderRadius: borderRadius,
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              // Decode at a display-sized pixel width, not the full 800px
              // the CDN serves: the grid cell is ~170 logical px and the
              // product-page hero ~350, so this roughly halves decode time.
              maxWidthDiskCache: 640,
              // A network image must never leave a hole in the grid. Falling
              // back to the tint keeps the row height identical, which matters
              // because the grid is uniform by construction.
              errorWidget: (_, __, ___) => _placeholder(context),
              placeholder: (context, _) => _placeholder(context),
              // Cross-fade in rather than popping, so the layout is stable.
              fadeInDuration: fadeInDuration,
              placeholderFadeInDuration: fadeInDuration,
            ),
          ),
        ),
      );
    }
    return _frame(context, _placeholder(context));
  }

  Widget _placeholder(BuildContext context) {
    final tint = tintOrFallback(this.tint, seed);
    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // Two stops of the same tint, so the field has depth without
            // introducing a colour that is not the product's own.
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint,
                Color.alphaBlend(const Color(0x1AF5F5F7), tint),
              ],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: StoreTheme.spaceLg,
                vertical: StoreTheme.spaceMd,
              ),
              // The name set deliberately, at a size that reads as a design
              // choice rather than as a missing-image message.
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                        color: StoreTheme.placeholderInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
