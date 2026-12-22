import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/plant.dart';
import '../services/perenual_service.dart';
import '../services/plant_identifier_service.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../widgets/top_bar.dart';
import '../widgets/photo_picker.dart';
import '../widgets/primitives.dart';
import '../widgets/search_field.dart';
import '../widgets/section_header.dart';
import '../widgets/species_search_results.dart';
import '../widgets/species_thumbnail.dart';
import 'plant_form_screen.dart';

/// What was chosen: a species, and the photo used to identify it, if any.
typedef SpeciesChoice = ({String species, String? commonName, File? photo});

const _common = [
  'Epipremnum aureum',
  'Monstera deliciosa',
  'Dracaena trifasciata',
  'Spathiphyllum wallisii',
  'Chlorophytum comosum',
  'Ficus lyrata',
];

/// "Which plant is it?" - from a photo, or by name.
///
/// The first step of adding a plant, going on to its details and returning
/// the saved [Plant]. With [choosing] it only returns a [SpeciesChoice], to
/// correct the species of a plant you already have.
class AddPlantScreen extends StatefulWidget {
  final String? spaceId;
  final bool choosing;

  const AddPlantScreen({super.key, this.spaceId, this.choosing = false});

  @override
  State<AddPlantScreen> createState() => _AddPlantScreenState();
}

class _AddPlantScreenState extends State<AddPlantScreen> {
  final _search = TextEditingController();

  File? _photo;
  bool _identifying = false;
  String? _problem;
  List<PlantSuggestion> _matches = const [];
  List<PerenualSpeciesSummary> _suggested = const [];

  @override
  void initState() {
    super.initState();
    _loadSuggested();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSuggested() async {
    final library = await SpeciesLibrary.load();
    if (!mounted) return;
    setState(
      () =>
          _suggested = [
            for (final name in _common)
              if (library.find(name) case final found?) found,
          ],
    );
  }

  Future<void> _takePhoto(ImageSource source) async {
    final photo = await pickPhoto(context, source);
    if (photo == null || !mounted) return;
    setState(() => _photo = photo);
    await _identify();
  }

  Future<void> _identify() async {
    final photo = _photo!;
    setState(() {
      _identifying = true;
      _problem = null;
      _matches = const [];
    });
    List<PlantSuggestion> matches = const [];
    String? problem;
    try {
      matches = await PlantIdentifierService().identify(photo);
      if (matches.isEmpty) {
        problem =
            'No match for this photo. Try a closer one of a single leaf or '
            'flower, in good light, or search by name above.';
      }
    } on IdentifyLimitReached {
      problem =
          "That's all the photo matches for today. You can still search by "
          'name above, and this photo will be kept.';
    } catch (e) {
      debugPrint('Plant identification failed: $e');
      problem =
          "Couldn't check this photo. Try again, or search by name above.";
    }
    if (!mounted || photo != _photo) return;
    setState(() {
      _identifying = false;
      _matches = matches;
      _problem = problem;
    });
  }

  Future<void> _choose(String species, String? commonName) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.choosing) {
      Navigator.pop<SpeciesChoice>(context, (
        species: species,
        commonName: commonName,
        photo: _photo,
      ));
      return;
    }
    final saved = await Navigator.push<Plant>(
      context,
      appRoute(
        PlantFormScreen(
          species: species,
          commonName: commonName,
          photo: _photo,
          spaceId: widget.spaceId,
        ),
      ),
    );
    if (saved != null && mounted) Navigator.pop(context, saved);
  }

  Widget _start() {
    final p = context.palette;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
          child: AppCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Not sure what it's called?",
                  style: AppTheme.plantNameStyle(context, size: 19),
                ),
                const SizedBox(height: 5),
                Text(
                  'Take a clear photo of a leaf or flower and Thicket will '
                  'look for a match.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: p.inkSoft,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _takePhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 20),
                  label: const Text('Take a photo'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _takePhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 20),
                  label: const Text('Choose from library'),
                ),
              ],
            ),
          ),
        ),
        if (_suggested.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(Gap.screen, 26, Gap.screen, 0),
            child: SectionHeader('Common houseplants'),
          ),
          for (final s in _suggested)
            SpeciesRow(
              species: s,
              onTap: () => _choose(s.scientificName, s.commonName),
            ),
        ],
      ],
    );
  }

  Widget _photoResults() {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.mdAll,
                child: Image.file(
                  _photo!,
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                  cacheWidth: 288,
                  errorBuilder:
                      (_, __, ___) =>
                          Container(width: 96, height: 96, color: p.ground2),
                ),
              ),
              Gap.md,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _identifying
                          ? 'Looking for matches…'
                          : _matches.isEmpty
                          ? 'No match yet'
                          : 'Which one is it?',
                      style: AppTheme.plantNameStyle(context, size: 19),
                    ),
                    TextButton(
                      onPressed:
                          _identifying
                              ? null
                              : () async {
                                final choice = await choosePhoto(
                                  context,
                                  title: 'Use another photo',
                                );
                                if (choice?.file == null || !mounted) return;
                                setState(() => _photo = choice!.file);
                                await _identify();
                              },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('Use another photo'),
                    ),
                  ],
                ),
              ),
              if (_identifying)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2.5),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
            child: AppCard(
              flat: true,
              bordered: true,
              child: Text(
                _problem!,
                style: TextStyle(fontSize: 14, height: 1.5, color: p.inkSoft),
              ),
            ),
          ),
        for (final m in _matches)
          AppRow(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.screen,
              vertical: 9,
            ),
            leading: SpeciesThumbnail(
              key: ValueKey(m.scientificName),
              scientificName: m.scientificName,
              size: 58,
            ),
            title: m.commonName ?? m.scientificName,
            serifTitle: true,
            subtitle: m.commonName == null ? null : m.scientificName,
            subtitleItalic: true,
            trailing: Text(
              '${(m.score * 100).round()}%',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: m.score >= 0.4 ? p.fern : p.inkFaint,
              ),
            ),
            chevron: true,
            onTap: () => _choose(m.scientificName, m.commonName),
          ),
        if (_matches.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 0),
            child: Text(
              'None of these? Search by name above. The photo will be kept.',
              style: TextStyle(fontSize: 13, height: 1.5, color: p.inkSoft),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    return Scaffold(
      appBar: TopBar(title: widget.choosing ? 'Change species' : 'Add a plant'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 8, Gap.screen, 8),
            child: SearchField(
              controller: _search,
              hintText: 'Search by name',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child:
                query.isNotEmpty
                    ? SpeciesSearchResults(
                      query: query,
                      onSelect: (s) => _choose(s.scientificName, s.commonName),
                      footer: AppRow(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.screen,
                          12,
                          Gap.screen,
                          12,
                        ),
                        leading: const IconTile(Icons.edit_outlined, size: 48),
                        title: 'Use "$query"',
                        subtitle:
                            "Not listed? Add it and set its care yourself",
                        chevron: true,
                        onTap: () => _choose(query, null),
                      ),
                    )
                    : _photo != null
                    ? _photoResults()
                    : _start(),
          ),
        ],
      ),
    );
  }
}
