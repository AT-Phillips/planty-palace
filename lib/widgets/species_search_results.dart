import 'dart:async';

import 'package:flutter/material.dart';

import '../services/perenual_service.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import 'empty_state.dart';
import 'primitives.dart';
import 'shimmer.dart';
import 'species_thumbnail.dart';
import '../styles/thicket_icons.dart';

/// One species in a list.
class SpeciesRow extends StatelessWidget {
  final PerenualSpeciesSummary species;
  final VoidCallback onTap;
  final Widget? trailing;

  const SpeciesRow({
    super.key,
    required this.species,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final common = species.commonName;
    return AppRow(
      padding: const EdgeInsets.symmetric(horizontal: Gap.screen, vertical: 9),
      leading: SpeciesThumbnail(
        key: ValueKey(species.scientificName),
        scientificName: species.scientificName,
        imageUrl: species.thumbnailUrl,
      ),
      title: common ?? species.scientificName,
      serifTitle: true,
      subtitle: common == null ? null : species.scientificName,
      subtitleItalic: true,
      trailing: trailing,
      chevron: trailing == null,
      onTap: onTap,
    );
  }
}

/// One species as a picture, for browsing rather than looking something up.
class SpeciesTile extends StatelessWidget {
  final PerenualSpeciesSummary species;
  final double width;
  final VoidCallback onTap;

  const SpeciesTile({
    super.key,
    required this.species,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final common = species.commonName;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SpeciesThumbnail(
              scientificName: species.scientificName,
              imageUrl: species.thumbnailUrl,
              size: width,
            ),
            const SizedBox(height: 8),
            Text(
              common ?? species.scientificName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.plantNameStyle(context, size: 17),
            ),
            if (common != null)
              Text(
                species.scientificName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: context.palette.inkSoft,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Results for [query] as it is typed: the app's own library at once, and the
/// online catalog once typing pauses if the library has nothing.
class SpeciesSearchResults extends StatefulWidget {
  final String query;
  final ValueChanged<PerenualSpeciesSummary> onSelect;

  /// Shown after the results, and while there are none.
  final Widget? footer;

  const SpeciesSearchResults({
    super.key,
    required this.query,
    required this.onSelect,
    this.footer,
  });

  @override
  State<SpeciesSearchResults> createState() => _SpeciesSearchResultsState();
}

class _SpeciesSearchResultsState extends State<SpeciesSearchResults> {
  Timer? _pause;
  List<PerenualSpeciesSummary> _results = const [];
  bool _searching = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void didUpdateWidget(SpeciesSearchResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _search();
  }

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  Future<void> _search() async {
    _pause?.cancel();
    final query = widget.query;
    final local = (await SpeciesLibrary.load()).search(query);
    if (!mounted || query != widget.query) return;
    if (local.isNotEmpty || query.trim().length < 3) {
      _show(local);
      return;
    }
    setState(() {
      _searching = true;
      _failed = false;
      _results = const [];
    });
    _pause = Timer(const Duration(milliseconds: 600), () async {
      try {
        final online = await PerenualService().searchSpecies(query);
        if (mounted && query == widget.query) _show(online);
      } catch (e) {
        debugPrint('Species search failed: $e');
        if (mounted && query == widget.query) _show(const [], failed: true);
      }
    });
  }

  void _show(List<PerenualSpeciesSummary> results, {bool failed = false}) {
    setState(() {
      _results = results;
      _searching = false;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_searching) {
      // The footer is a way on, so it doesn't wait for a slow connection.
      return Column(
        children: [
          const Expanded(child: SearchSkeletonList()),
          if (widget.footer != null) widget.footer!,
        ],
      );
    }
    if (_results.isEmpty) {
      return Column(
        children: [
          Expanded(
            child: EmptyState(
              icon: _failed ? Icons.cloud_off_rounded : ThicketIcons.explore,
              title: _failed ? "Couldn't search online" : 'No matches',
              message:
                  _failed
                      ? "It isn't in Thicket's own library, and the online "
                          'one could not be reached. Check your connection.'
                      : 'Try another name or spelling.',
            ),
          ),
          if (widget.footer != null) widget.footer!,
        ],
      );
    }
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      itemCount: _results.length + (widget.footer == null ? 0 : 1),
      itemBuilder: (context, i) {
        if (i == _results.length) return widget.footer!;
        final species = _results[i];
        return SpeciesRow(
          key: ValueKey(species.id),
          species: species,
          onTap: () => widget.onSelect(species),
        );
      },
    );
  }
}
