import 'package:flutter/material.dart';

import '../content/guides_content.dart';
import '../services/perenual_service.dart';
import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import '../utils/app_page_route.dart';
import '../utils/haptics.dart';
import '../widgets/top_bar.dart';
import '../widgets/primitives.dart';
import '../widgets/search_field.dart';
import '../widgets/section_header.dart';
import '../widgets/species_photo.dart';
import '../widgets/species_search_results.dart';
import '../widgets/species_thumbnail.dart';
import 'info_screen.dart';
import 'species_detail_screen.dart';
import 'species_list_screen.dart';
import 'wishlist_screen.dart';

/// The kinds of plant to browse, as (title, tag in the library, the one whose
/// photo stands for it).
const _groups = <(String, String, String)>[
  ('Flowering', 'flower', 'Anthurium andraeanum'),
  ('Succulents', 'succulent', 'Echeveria elegans'),
  ('Cacti', 'cactus', 'Echinocactus grusonii'),
  ('Ferns', 'fern', 'Nephrolepis exaltata'),
  ('Palms', 'palm', 'Chamaedorea elegans'),
  ('Orchids', 'orchid', 'Phalaenopsis amabilis'),
  ('Herbs', 'herb', 'Ocimum basilicum'),
  ('Trees', 'tree', 'Acer palmatum'),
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
    return LayoutBuilder(
      builder: (context, box) {
        // Four to a row, or two when the phone's text is large.
        final large = MediaQuery.textScalerOf(context).scale(13) > 17;
        final columns = large ? 2 : 4;
        final width = (box.maxWidth - 14 * (columns - 1)) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 16,
          children: [
            for (final (title, group, example) in _groups)
              SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.selection();
                      _push(SpeciesListScreen(title, group: group));
                    },
                    child: Column(
                      children: [
                        SpeciesThumbnail(scientificName: example, size: width),
                        const SizedBox(height: 7),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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
      padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 32),
      children: [
        _Collection(
          title: 'Safe for pets',
          subtitle: 'Not toxic to cats and dogs',
          icon: ThicketIcons.pets,
          color: context.palette.canopy,
          example: 'Goeppertia orbifolia',
          onTap:
              () => _push(
                const SpeciesListScreen('Safe for pets', petSafe: true),
              ),
        ),
        const SizedBox(height: 12),
        _Collection(
          title: 'Easy to look after',
          subtitle: 'Good first plants',
          icon: ThicketIcons.easy,
          color: const Color(0xFF8A4E30),
          example: 'Dracaena trifasciata',
          onTap:
              () => _push(
                const SpeciesListScreen('Easy to look after', easy: true),
              ),
        ),
        const SizedBox(height: 12),
        _Collection(
          title: 'Fine in low light',
          subtitle: 'For darker rooms',
          icon: ThicketIcons.moon,
          color: const Color(0xFF274459),
          example: 'Zamioculcas zamiifolia',
          onTap:
              () => _push(
                const SpeciesListScreen('Fine in low light', lowLight: true),
              ),
        ),
        const SizedBox(height: 30),
        SectionHeader(
          'By type',
          action: SectionAction(
            label: 'See all',
            icon: null,
            onPressed: () => _push(const SpeciesListScreen('All plants')),
          ),
        ),
        _groupTiles(),
        const SizedBox(height: 30),
        const SectionHeader('Care guides', padding: EdgeInsets.only(bottom: 4)),
        Column(
          children: [
            for (final guide in guides)
              AppRow(
                padding: const EdgeInsets.symmetric(vertical: 12),
                leading: Icon(
                  guide.icon,
                  size: 25,
                  color: context.palette.fern,
                ),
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
            icon: const Icon(ThicketIcons.heart),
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

/// A wide, colored way in to one collection, with a plant from it.
class _Collection extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String example;
  final VoidCallback onTap;

  const _Collection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.example,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const shape = BorderRadius.only(
      topLeft: Radius.circular(40),
      topRight: Radius.circular(8),
      bottomRight: Radius.circular(40),
      bottomLeft: Radius.circular(8),
    );
    return Semantics(
      button: true,
      child: Material(
        color: color,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Haptics.selection();
            onTap();
          },
          child: Stack(
            children: [
              // The photo's edge is a leaf's curve.
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: 136,
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(64),
                  ),
                  child: SpeciesPicture(name: example),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 108),
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 14, 148, 14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 22, color: p.onCanopySoft),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: AppTheme.plantNameStyle(
                        context,
                        size: 20,
                      ).copyWith(color: p.onCanopy),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13.5, color: p.onCanopySoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
