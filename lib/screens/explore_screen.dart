import 'package:flutter/material.dart';

import '../content/guides_content.dart';
import '../services/perenual_service.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../widgets/top_bar.dart';
import '../widgets/primitives.dart';
import '../widgets/search_field.dart';
import '../widgets/section_header.dart';
import '../widgets/species_search_results.dart';
import 'info_screen.dart';
import 'species_detail_screen.dart';
import 'species_list_screen.dart';
import 'wishlist_screen.dart';

/// The kinds of plant to browse, as (title, tag in the library, icon).
const _groups = <(String, String, IconData)>[
  ('Flowering', 'flower', Icons.local_florist_outlined),
  ('Succulents', 'succulent', Icons.spa_outlined),
  ('Cacti', 'cactus', Icons.wb_sunny_outlined),
  ('Ferns', 'fern', Icons.eco_outlined),
  ('Palms', 'palm', Icons.beach_access_outlined),
  ('Orchids', 'orchid', Icons.filter_vintage_outlined),
  ('Herbs', 'herb', Icons.restaurant_outlined),
  ('Trees', 'tree', Icons.park_outlined),
];

/// Plants you don't have yet, and how to look after plants in general.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _push(Widget page) => Navigator.push(context, appRoute<void>(page));

  void _open(PerenualSpeciesSummary species) {
    FocusManager.instance.primaryFocus?.unfocus();
    _push(SpeciesDetailScreen(species: species));
  }

  Widget _groupTiles() {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (title, group, icon) in _groups)
              SizedBox(
                width: width,
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  onTap: () => _push(SpeciesListScreen(title, group: group)),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: p.fern),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _browse() {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(Gap.screen, 10, Gap.screen, 28),
      children: [
        const SectionHeader('Find a plant'),
        RowCard(
          children: [
            AppRow(
              leading: const IconTile(Icons.pets_outlined),
              title: 'Safe for pets',
              subtitle: 'Not toxic to cats and dogs',
              chevron: true,
              onTap:
                  () => _push(
                    const SpeciesListScreen('Safe for pets', petSafe: true),
                  ),
            ),
            AppRow(
              leading: const IconTile(Icons.sentiment_satisfied_outlined),
              title: 'Easy to look after',
              subtitle: 'Good first plants',
              chevron: true,
              onTap:
                  () => _push(
                    const SpeciesListScreen('Easy to look after', easy: true),
                  ),
            ),
            AppRow(
              leading: const IconTile(Icons.nights_stay_outlined),
              title: 'Fine in low light',
              subtitle: 'For darker rooms',
              chevron: true,
              onTap:
                  () => _push(
                    const SpeciesListScreen(
                      'Fine in low light',
                      lowLight: true,
                    ),
                  ),
            ),
          ],
        ),
        Gap.lg,
        SectionHeader(
          'By type',
          action: SectionAction(
            label: 'See all',
            icon: null,
            onPressed: () => _push(const SpeciesListScreen('All plants')),
          ),
        ),
        _groupTiles(),
        Gap.lg,
        const SectionHeader('Care guides'),
        RowCard(
          children: [
            for (final guide in guides)
              AppRow(
                leading: IconTile(guide.icon),
                title: guide.title,
                subtitle: guide.summary,
                chevron: true,
                onTap:
                    () => _push(
                      InfoScreen(title: guide.title, qaEntries: guide.sections),
                    ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    return Scaffold(
      appBar: TopBar(
        title: 'Explore',
        actions: [
          IconButton(
            onPressed: () => _push(const WishlistScreen()),
            tooltip: 'Wishlist',
            icon: const Icon(Icons.favorite_border_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 8),
            child: SearchField(
              controller: _search,
              hintText: 'Search all plants',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child:
                query.isEmpty
                    ? _browse()
                    : SpeciesSearchResults(query: query, onSelect: _open),
          ),
        ],
      ),
    );
  }
}
