/// Saved for later - the wishlist, plus the vendors you follow.
///
/// Everything here is drawn from local sources: the [SavedStore] and
/// [SavedVendorStore] slug lists, and the catalog already in memory. A saved
/// slug whose product is gone from the catalog simply does not render; a
/// catalog that has not loaded yet shows the same grid the shop shows, so the
/// shape is familiar. Saving again costs nothing: the toggles write through to
/// the stores, and this screen rebuilds from their streams.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog_scope.dart';
import '../services/catalog_service.dart';
import '../services/local_stores.dart';
import '../store_scope.dart';
import '../theme.dart';
import '../widgets/product_card.dart';
import '../widgets/skeleton.dart';
import '../widgets/states.dart';
import 'main_shell.dart';
import 'product_screen.dart';
import 'vendor_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = StoreScope.of(context);
    final saved = scope.saved;
    final savedVendors = scope.savedVendors;
    final service = CatalogScope.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved'),
        actions: [
          _ClearAllAction(saved: saved),
          const SizedBox(width: StoreTheme.spaceSm),
        ],
      ),
      // Pull down to refresh the catalog - the saved lists are local, but the
      // products they point at come from the network.
      body: RefreshIndicator(
        onRefresh: () => service.load(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _VendorsStrip(store: savedVendors)),
            SliverToBoxAdapter(
              child: StreamBuilder<List<String>>(
                stream: saved.stream,
                initialData: saved.state,
                builder: (context, savedSnapshot) {
                  return StreamBuilder<CatalogState>(
                    stream: service.stream,
                    initialData: service.state,
                    builder: (context, catalogSnapshot) {
                      final state = catalogSnapshot.data ?? CatalogState.empty;
                      final catalog = state.catalog;

                      if (catalog == null) {
                        if (state.isLoading) {
                          return const SkeletonProductGrid(count: 2);
                        }
                        return StoreErrorState(
                          message: state.error,
                          onRetry: () => service.load(),
                        );
                      }

                      final slugs = savedSnapshot.data ?? const <String>[];
                      final bySlug = {for (final p in catalog.products) p.slug: p};
                      final products = [
                        for (final slug in slugs)
                          if (bySlug[slug] != null) bySlug[slug]!,
                      ];

                      if (products.isEmpty) {
                        return StoreEmptyState(
                          icon: Icons.favorite_border_rounded,
                          title: 'Nothing saved yet',
                          message: 'Tap the heart on any product — it will wait '
                              'for you here, on this device.',
                          actionLabel: 'Browse products',
                          onAction: () {
                            // Inside the shell, switch tabs; outside it, do
                            // nothing rather than dead-end.
                            ShellSwitcher.maybeSwitchTo(context, ShellTab.shop);
                          },
                        );
                      }

                      return ProductGrid(
                        products: products,
                        heroTagSuffix: '-saved',
                        onTap: (p) => Navigator.of(context).push(
                          productRoute(p.slug, heroTagSuffix: '-saved'),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hearted vendors, above the saved products and deliberately unlike them: a
/// wide row with the vendor's name in the display face, not a card.
class _VendorsStrip extends StatelessWidget {
  const _VendorsStrip({required this.store});

  final SavedVendorStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<List<String>>(
      stream: store.stream,
      initialData: store.state,
      builder: (context, snapshot) {
        final names = snapshot.data ?? const <String>[];
        if (names.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('VENDORS YOU FOLLOW', style: theme.textTheme.labelSmall),
              const SizedBox(height: 8),
              for (final name in names)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: StoreTheme.surface,
                    borderRadius: StoreTheme.rMd,
                    child: InkWell(
                      borderRadius: StoreTheme.rMd,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => VendorScreen(name: name)),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: StoreTheme.rMd,
                          border: Border.all(color: StoreTheme.line),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.storefront_outlined,
                                size: 20, color: StoreTheme.inkAccent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Trash icon that only appears when there is something to clear, and only
/// ever clears after a confirmation.
class _ClearAllAction extends StatelessWidget {
  const _ClearAllAction({required this.saved});

  final SavedStore saved;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<String>>(
      stream: saved.stream,
      initialData: saved.state,
      builder: (context, snapshot) {
        final count = snapshot.data?.length ?? 0;
        if (count == 0) return const SizedBox.shrink();

        return IconButton(
          tooltip: 'Clear saved',
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => _confirm(context, count),
        );
      },
    );
  }

  Future<void> _confirm(BuildContext context, int count) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear saved?'),
        content: Text(
          'Remove ${count == 1 ? 'this product' : 'all $count products'} from your saved list on this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      unawaited(saved.clear());
    }
  }
}
