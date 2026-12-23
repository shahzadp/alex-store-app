import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../catalog_scope.dart';
import '../models/catalog.dart';
import '../services/catalog_service.dart';
import '../services/launcher.dart';
import '../store_scope.dart';
import '../theme.dart';
import '../widgets/product_card.dart';
import '../widgets/vendor_check_badge.dart';
import 'product_screen.dart';

/// One vendor's profile and everything they sell - the app's vendor.html.
///
/// The profile is optional: without a `vendors` row the page still works from
/// the products that carry the name. The heart is per device
/// ([StoreScope.savedVendors]) and puts this vendor's products first in the
/// shop, for that shopper only.
class VendorScreen extends StatelessWidget {
  const VendorScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final service = CatalogScope.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      // Subscribed to the catalog stream, so a pull-to-refresh actually
      // rebuilds this page - reading `service.state` once left it showing the
      // old products until it was reopened from somewhere else.
      body: StreamBuilder<CatalogState>(
        stream: service.stream,
        initialData: service.state,
        builder: (context, snapshot) {
          final catalog = (snapshot.data ?? CatalogState.empty).catalog;
          final profile = catalog?.vendorProfile(name);
          final products = catalog == null
              ? const <Product>[]
              : catalog.products.where((p) => p.vendor == name).toList();

          return RefreshIndicator(
            onRefresh: () => service.load(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(StoreTheme.screenEdge,
                  StoreTheme.spaceMd, StoreTheme.screenEdge, 120 + StoreTheme.bottomSafeInset(context)),
              children: [
                _TrustCard(name: name, profile: profile, productCount: products.length),
                const SizedBox(height: StoreTheme.spaceXl),
                Text('EVERYTHING FROM THIS SELLER',
                    style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: StoreTheme.spaceMd),
                if (products.isEmpty)
                  Text('No products from this vendor yet.',
                      style: Theme.of(context).textTheme.bodyLarge)
                else
                  ProductGrid(
                    products: products,
                    padding: EdgeInsets.zero,
                    heroTagSuffix: '-vendor',
                    onTap: (p) => Navigator.of(context).push(
                      productRoute(p.slug, heroTagSuffix: '-vendor'),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The trust card: who the vendor is before any product, mirroring the site.
class _TrustCard extends StatelessWidget {
  const _TrustCard({
    required this.name,
    required this.profile,
    required this.productCount,
  });

  final String name;
  final VendorProfile? profile;
  final int productCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = this.profile;
    final imageUrl = profile?.imageUrl;
    final profileLinks = <VendorLink>[
      if (profile?.link != null) profile!.link!,
      if (profile?.portfolioLink != null) profile!.portfolioLink!,
    ];

    return Container(
      padding: const EdgeInsets.all(StoreTheme.spaceLg),
      decoration: BoxDecoration(
        color: StoreTheme.surface,
        border: Border.all(color: StoreTheme.line),
        borderRadius: StoreTheme.rMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 64,
                  height: 64,
                  // The disk cache, at the size this 64px circle actually
                  // decodes - not a full-resolution photo re-fetched every
                  // time the vendor page opens.
                  child: imageUrl == null
                      ? _initial(theme)
                      : CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          maxWidthDiskCache: 160,
                          maxHeightDiskCache: 160,
                          fadeInDuration: const Duration(milliseconds: 90),
                          placeholder: (_, __) => _initial(theme),
                          errorWidget: (_, __, ___) => _initial(theme),
                        ),
                ),
              ),
              const SizedBox(width: StoreTheme.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: name,
                        children: [
                          if (profile?.check != null)
                            WidgetSpan(
                              // Inline with the text's middle, so the tick
                              // sits on the name rather than floating beside
                              // a Row that centres the whole line box.
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: VendorCheckBadge(
                                  check: profile!.check!,
                                  size: 16,
                                ),
                              ),
                            ),
                        ],
                      ),
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$productCount ${productCount == 1 ? 'product' : 'products'}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              _VendorHeart(name: name),
            ],
          ),
          if (profile != null && profile.description.isNotEmpty) ...[
            const SizedBox(height: StoreTheme.spaceMd),
            Text(profile.description, style: theme.textTheme.bodyLarge),
          ],
          if (profileLinks.isNotEmpty) ...[
            const SizedBox(height: StoreTheme.spaceMd),
            Wrap(
              spacing: StoreTheme.spaceSm,
              runSpacing: StoreTheme.spaceSm,
              children: [
                for (final link in profileLinks)
                  _VendorSocialLink(link: link, vendorName: name),
              ],
            ),
          ],
          if (profile != null && profile.whatsapp.isNotEmpty) ...[
            const SizedBox(height: StoreTheme.spaceMd),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: StoreTheme.whatsapp,
                foregroundColor: StoreTheme.whatsappOnAccent,
              ),
              onPressed: () => openWhatsApp(
                context: context,
                number: profile.whatsapp,
                message: profile.orderMessage,
              ),
              icon: const Icon(Icons.chat_outlined, size: 18),
              label: const Text('Contact vendor on WhatsApp'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _initial(ThemeData theme) {
    return Container(
      color: StoreTheme.line,
      alignment: Alignment.center,
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: theme.textTheme.headlineSmall?.copyWith(color: StoreTheme.inkAccent),
      ),
    );
  }
}

/// The vendor's public profile link, as a compact pill: platform overline,
/// handle beneath, and an external-link mark. Never the raw URL.
class _VendorSocialLink extends StatelessWidget {
  const _VendorSocialLink({required this.link, required this.vendorName});

  final VendorLink link;
  final String vendorName;

  IconData _platformIcon() => switch (link.platform) {
        'TikTok' => Icons.music_note_rounded,
        'Instagram' => Icons.photo_camera_outlined,
        'Facebook' => Icons.facebook_rounded,
        'YouTube' => Icons.play_circle_outline_rounded,
        'X' || 'Twitter' => Icons.alternate_email_rounded,
        'Portfolio' => Icons.work_outline_rounded,
        _ => Icons.link_rounded,
      };

  Future<void> _open(BuildContext context) async {
    final opened = await launch(link.url);
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Could not open ${link.platform}')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$vendorName on ${link.platform}${link.handle.isEmpty ? '' : ' (${link.handle})'}',
      child: Material(
        color: StoreTheme.surface,
        shape: const StadiumBorder(side: BorderSide(color: StoreTheme.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: StoreTheme.bg,
                    shape: BoxShape.circle,
                    border: Border.all(color: StoreTheme.line),
                  ),
                  child: Icon(
                    _platformIcon(),
                    size: 17,
                    color: StoreTheme.ink,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      link.platform.toUpperCase(),
                      style: theme.textTheme.labelSmall
                          ?.copyWith(fontSize: 10, height: 1.1),
                    ),
                    if (link.handle.isNotEmpty)
                      Text(
                        link.handle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                const Icon(Icons.north_east_rounded,
                    size: 16, color: StoreTheme.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The heart that keeps this vendor's products on top of the shop, per device.
class _VendorHeart extends StatelessWidget {
  const _VendorHeart({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scope = StoreScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final store = scope.savedVendors;
    return StreamBuilder<List<String>>(
      stream: store.stream,
      initialData: store.state,
      builder: (context, snapshot) {
        final saved = (snapshot.data ?? const []).contains(name);
        return IconButton(
          onPressed: () => store.toggle(name),
          tooltip: saved ? 'Stop showing $name first' : 'Show $name products first',
          icon: Icon(
            saved ? Icons.favorite : Icons.favorite_border,
            color: saved ? StoreTheme.accent : StoreTheme.inkMuted,
          ),
        );
      },
    );
  }
}
