import 'package:flutter/material.dart';

import '../models/catalog.dart';
import '../theme.dart';

/// A vendor's check mark: gold for the shop, blue for a trusted partner.
///
/// A filled disc with a white tick rather than a bare icon, so it stays
/// legible at avatar size and against a photograph.
class VendorCheckBadge extends StatelessWidget {
  const VendorCheckBadge({
    super.key,
    required this.check,
    this.size = 18,
    this.ring = false,
  });

  final VendorCheck check;
  final double size;

  /// A surface-coloured ring, for when the badge sits on an image.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final gold = check == VendorCheck.gold;
    return Semantics(
      label: gold ? 'Gold verified' : 'Verified',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: gold ? StoreTheme.verifiedGold : StoreTheme.verifiedBlue,
          shape: BoxShape.circle,
          border: ring
              ? Border.all(color: StoreTheme.surface, width: 2)
              : null,
        ),
        child: Icon(
          Icons.check_rounded,
          size: size * 0.66,
          color: Colors.white,
        ),
      ),
    );
  }
}
