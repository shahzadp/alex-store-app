import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../catalog_scope.dart';
import '../services/catalog_service.dart';
import '../models/catalog.dart';
import '../services/launcher.dart';
import '../services/whatsapp.dart';
import '../store_scope.dart';
import '../theme.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import '../widgets/product_row.dart';
import '../widgets/skeleton.dart';
import '../widgets/states.dart';
import '../widgets/vendor_check_badge.dart';
import 'main_shell.dart';
import 'product_screen.dart';
import 'shop_screen.dart';
import 'vendor_screen.dart';

/// The shop's front door.
///
/// Structure follows the site's index page: the hero, then the product grid,
/// then collections. Products come first because the grid is what a shopper
/// came for; collections are the browse-after. Nothing that a shopper has to
/// dismiss first, and no cart, because there is no cart (MEMORY.md §3).
///
/// The old free-delivery strip used to sit above all of this. It is gone: the
/// same offer is now a claimable voucher shown once (see `voucher_prompt.dart`)
/// and a quiet line in the footer, which is where the site keeps it too.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = CatalogScope.of(context);

    return StreamBuilder<CatalogState>(
      stream: service.stream,
      initialData: service.state,
      builder: (context, snapshot) {
        final state = snapshot.data ?? CatalogState.empty;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: _Body(state: state),
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final CatalogState state;

  @override
  Widget build(BuildContext context) {
    final catalog = state.catalog;

    if (catalog == null) {
      if (state.isLoading) {
        // Same shape as the shop, in the same place: a shopper who has seen this
        // once can predict what is coming, which is the whole point. A lone
        // spinner said "loading" but not "about to be a shop".
        return const SkeletonProductGrid(count: 4);
      }
      return _LoadError(message: state.error);
    }

    return RefreshIndicator(
      // Pull to refresh, so a catalog published while the app is open can be
      // pulled in without relaunching. Every refresh re-reads catalog.json —
      // including its vectors — so new products need no app update.
      onRefresh: () async {
        await CatalogScope.of(context).load();
      },
      color: StoreTheme.accent,
      backgroundColor: StoreTheme.surface,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Hero(catalog: catalog)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 36, 20, 8),
              child: Row(
                children: [
                  Text('Shop',
                      style: Theme.of(context).textTheme.headlineSmall),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _openShop(context),
                    child: const Text('All products'),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ProductGrid(
              products: catalog.products,
              heroTagSuffix: '-home',
              onTap: (p) =>
                  _openProduct(context, p, heroTagSuffix: '-home'),
            ),
          ),
          SliverToBoxAdapter(
            child: _RecentlyViewed(catalog: catalog),
          ),
          if (catalog.collections.isNotEmpty)
            SliverToBoxAdapter(
                child: _Collections(collections: catalog.collections)),
          const SliverToBoxAdapter(child: _Footer()),
          // Clears the three-button navigation bar. The grid above adds its own
          // inset, but the footer is the last thing here and it was landing
          // under the nav buttons on a handset.
          SliverToBoxAdapter(
            child: SizedBox(height: 28 + StoreTheme.bottomSafeInset(context)),
          ),
        ],
      ),
    );
  }

  /// The shell switches to the Shop tab when it is present (it always is in
  /// the app); stand-alone tests and pushes fall back to a route.
  static void _openShop(BuildContext context) {
    if (ShellSwitcher.maybeSwitchTo(context, ShellTab.shop)) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ShopScreen()),
    );
  }

  static void _openProduct(
    BuildContext context,
    Product product, {
    String heroTagSuffix = '',
  }) {
    Navigator.of(context).push(
      productRoute(product.slug, heroTagSuffix: heroTagSuffix),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.catalog});

  final Catalog catalog;

  /// Vendors to show, profile first and then any name that only appears on a
  /// product. A vendor without a profile still gets a tile (its initial), so
  /// the row is never emptier than the shop itself.
  static List<({String name, VendorProfile? profile})> _vendors(
    Catalog catalog,
  ) {
    final entries = <({String name, VendorProfile? profile})>[];
    final seen = <String>{};

    void add(String name, VendorProfile? profile) {
      final trimmed = name.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) return;
      entries.add((name: trimmed, profile: profile));
    }

    for (final vendor in catalog.vendors) {
      add(vendor.name, vendor);
    }
    for (final name in catalog.vendorNames) {
      add(name, catalog.vendorProfile(name));
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vendors = _vendors(catalog);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(catalog.store.name, style: theme.textTheme.displaySmall),
          if (vendors.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('SHOP BY VENDOR', style: theme.textTheme.labelSmall),
            const SizedBox(height: 10),
            SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: vendors.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) => _VendorAvatar(
                  name: vendors[i].name,
                  profile: vendors[i].profile,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One vendor's face at the top of the home page: a round photo (or initial),
/// opened on tap. The name is not printed under it - a long press shows it, so
/// a row of familiar faces stays a row and not a wall of text.
class _VendorAvatar extends StatelessWidget {
  const _VendorAvatar({required this.name, required this.profile});

  final String name;
  final VendorProfile? profile;

  @override
  Widget build(BuildContext context) {
    final imageUrl = profile?.imageUrl;
    final check = profile?.check;

    return Tooltip(
      message: name,
      triggerMode: TooltipTriggerMode.longPress,
      child: Semantics(
        button: true,
        label: name,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => VendorScreen(name: name)),
          ),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: StoreTheme.surface,
                    border: Border.all(color: StoreTheme.line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: imageUrl == null || imageUrl.isEmpty
                      ? _initial(context)
                      : CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          maxWidthDiskCache: 160,
                          maxHeightDiskCache: 160,
                          fadeInDuration: const Duration(milliseconds: 90),
                          placeholder: (_, __) => _initial(context),
                          errorWidget: (_, __, ___) => _initial(context),
                        ),
                ),
                if (check != null)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: VendorCheckBadge(
                      check: check,
                      size: 18,
                      ring: true,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _initial(BuildContext context) {
    return ColoredBox(
      color: StoreTheme.line,
      child: Center(
        child: Text(
          name.isEmpty ? '?' : name[0].toUpperCase(),
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: StoreTheme.inkAccent),
        ),
      ),
    );
  }
}

class _Collections extends StatelessWidget {
  const _Collections({required this.collections});

  final List<ProductCollection> collections;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 34, 20, 12),
          child: Text('COLLECTIONS',
              style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.8,
                  color: StoreTheme.inkMuted)),
        ),
        SizedBox(
          height: 178,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: collections.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) =>
                _CollectionTile(collection: collections[i], seed: i),
          ),
        ),
      ],
    );
  }
}

/// A collection is editorial and deliberately not a product group
/// (CATALOG-GUIDE.md §6: linking them would be a schema change). So this is
/// a description, not a link into a filtered list — tapping it says what it
/// is rather than pretending it filters.
class _CollectionTile extends StatelessWidget {
  const _CollectionTile({required this.collection, required this.seed});

  final ProductCollection collection;
  final int seed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductImage(
            imageUrl: collection.imageUrl,
            tint: collection.tint,
            label: collection.title,
            seed: seed + 3,
            aspectRatio: 1.7,
          ),
          const SizedBox(height: 8),
          Text(
            collection.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 2),
          Text(
            collection.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogScope.of(context).state.catalog;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: 16),
          // Filled green: WhatsApp is the only purchase path, so it is the
          // one action on the page that gets the brand's green.
          if (catalog != null)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: StoreTheme.whatsapp,
                foregroundColor: StoreTheme.whatsappOnAccent,
              ),
              onPressed: () => openWhatsApp(
                context: context,
                number: catalog.store.whatsapp,
                message: 'Hello, I have a question about your products.',
              ),
              child: Text.rich(
                whatsappButtonLabel('Message the shop on '),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Recently viewed" — the strip of products this device opened, newest
/// first. Resolved against the catalog (a since-deleted product just drops
/// out of the row). Renders nothing — not even a heading — when empty.
class _RecentlyViewed extends StatelessWidget {
  const _RecentlyViewed({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final recent = StoreScope.maybeOf(context)?.recent;
    if (recent == null) return const SizedBox.shrink();

    return StreamBuilder<List<String>>(
      stream: recent.stream,
      initialData: recent.state,
      builder: (context, snapshot) {
        final slugs = snapshot.data ?? const <String>[];
        final bySlug = {for (final p in catalog.products) p.slug: p};
        final products = [
          for (final slug in slugs)
            if (bySlug[slug] != null) bySlug[slug]!,
        ];

        if (products.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          // A panel, not a quiet strip: a bordered surface so the section reads
          // as its own thing instead of blending into whatever is below it.
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            decoration: BoxDecoration(
              color: StoreTheme.surface,
              border: Border.all(color: StoreTheme.line),
              borderRadius: StoreTheme.rMd,
              boxShadow: StoreTheme.shadowSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history_rounded,
                        size: 20, color: StoreTheme.inkAccent),
                    const SizedBox(width: StoreTheme.spaceSm),
                    Text(
                      'Recently viewed',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 28),
                  child: Text(
                    'Pick up where you left off',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: StoreTheme.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(height: StoreTheme.spaceSm),
                ProductRow(
                  products: products,
                  heroTagPrefix: 'recent',
                  onTap: (p, heroTagSuffix) => Navigator.of(context).push(
                    productRoute(p.slug, heroTagSuffix: heroTagSuffix),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return StoreErrorState(
      message: message,
      onRetry: () => CatalogScope.of(context).load(),
    );
  }
}
