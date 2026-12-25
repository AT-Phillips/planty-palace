import 'package:flutter/material.dart';

import '../models/wishlist_item.dart';
import '../services/perenual_service.dart';
import '../services/species_library.dart';
import '../services/wishlist_repository.dart';
import '../utils/app_page_route.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/shimmer.dart';
import '../widgets/species_search_results.dart';
import 'species_detail_screen.dart';
import '../styles/thicket_icons.dart';

/// Species saved for later.
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<WishlistItem>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await WishlistRepository().getWishlist();
      if (!mounted) return;
      setState(() {
        _items = items;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Failed to load the wishlist: $e');
      if (mounted) setState(() => _failed = _items == null);
    }
  }

  Future<void> _open(WishlistItem item) async {
    final known = (await SpeciesLibrary.load()).find(item.scientificName);
    if (!mounted) return;
    await Navigator.push(
      context,
      appRoute<void>(SpeciesDetailScreen(species: known ?? _summary(item))),
    );
    // The heart may have been tapped off in there.
    if (mounted) _load();
  }

  static PerenualSpeciesSummary _summary(WishlistItem item) =>
      PerenualSpeciesSummary(
        id: PerenualSpeciesSummary.unknownId,
        scientificName: item.scientificName,
        commonName: item.commonName,
        thumbnailUrl: item.imageUrl,
      );

  Widget _body() {
    final items = _items;
    if (_failed) {
      return AppErrorView(
        message:
            'Your wishlist could not be loaded. Check your connection and '
            'try again.',
        onRetry: _load,
      );
    }
    if (items == null) return const SearchSkeletonList();
    if (items.isEmpty) {
      return const EmptyState(
        icon: ThicketIcons.heart,
        title: 'Nothing saved yet',
        message: 'Tap the heart on any plant in Explore to keep it here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final item in items)
          SpeciesRow(
            key: ValueKey(item.id),
            species: _summary(item),
            onTap: () => _open(item),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: const TopBar(title: 'Wishlist'), body: _body());
}
