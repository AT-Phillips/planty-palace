import 'package:flutter/material.dart';

import '../services/perenual_service.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/primitives.dart';
import '../widgets/species_search_results.dart';
import 'species_detail_screen.dart';

/// Species from the app's library, by [group] and by what they need.
class SpeciesListScreen extends StatefulWidget {
  final String title;
  final String? group;
  final bool petSafe;
  final bool easy;
  final bool lowLight;

  const SpeciesListScreen(
    this.title, {
    super.key,
    this.group,
    this.petSafe = false,
    this.easy = false,
    this.lowLight = false,
  });

  @override
  State<SpeciesListScreen> createState() => _SpeciesListScreenState();
}

class _SpeciesListScreenState extends State<SpeciesListScreen> {
  SpeciesLibrary? _library;
  late bool _petSafe = widget.petSafe;
  late bool _easy = widget.easy;
  late bool _lowLight = widget.lowLight;

  @override
  void initState() {
    super.initState();
    SpeciesLibrary.load().then((library) {
      if (mounted) setState(() => _library = library);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final species =
        _library?.browse(
          group: widget.group,
          petSafe: _petSafe,
          easy: _easy,
          lowLight: _lowLight,
        ) ??
        const <PerenualSpeciesSummary>[];

    return Scaffold(
      appBar: TopBar(title: widget.title),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // The filter that opened this list is its title already.
                if (!widget.petSafe)
                  FilterPill(
                    label: 'Pet safe',
                    selected: _petSafe,
                    onTap: () => setState(() => _petSafe = !_petSafe),
                  ),
                if (!widget.easy)
                  FilterPill(
                    label: 'Easy',
                    selected: _easy,
                    onTap: () => setState(() => _easy = !_easy),
                  ),
                if (!widget.lowLight)
                  FilterPill(
                    label: 'Low light',
                    selected: _lowLight,
                    onTap: () => setState(() => _lowLight = !_lowLight),
                  ),
              ],
            ),
          ),
          if (_library != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 4),
              child: Text(
                '${species.length} plant${species.length == 1 ? '' : 's'}',
                style: TextStyle(fontSize: 13, color: p.inkSoft),
              ),
            ),
          Expanded(
            child:
                _library != null && species.isEmpty
                    ? const EmptyState(
                      icon: Icons.filter_alt_off_outlined,
                      title: 'Nothing fits all of that',
                      message: 'Turn off a filter to see more plants.',
                    )
                    : _grid(species),
          ),
        ],
      ),
    );
  }

  Widget _grid(List<PerenualSpeciesSummary> species) {
    // Room for two lines of caption at whatever text size the phone uses.
    final caption = 14 + MediaQuery.textScalerOf(context).scale(43);
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth > 600 ? 4 : 2;
        final width =
            (box.maxWidth - Gap.screen * 2 - 14 * (columns - 1)) / columns;
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(
            Gap.screen,
            8,
            Gap.screen,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 20,
            crossAxisSpacing: 14,
            mainAxisExtent: width + caption,
          ),
          itemCount: species.length,
          itemBuilder:
              (context, i) => SpeciesTile(
                key: ValueKey(species[i].id),
                species: species[i],
                width: width,
                onTap:
                    () => Navigator.push(
                      context,
                      appRoute<void>(SpeciesDetailScreen(species: species[i])),
                    ),
              ),
        );
      },
    );
  }
}
