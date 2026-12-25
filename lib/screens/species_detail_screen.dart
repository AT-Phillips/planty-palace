import 'dart:async';

import 'package:flutter/material.dart';

import '../services/perenual_service.dart';
import '../services/species_cache_service.dart';
import '../services/species_library.dart';
import '../services/wikimedia_image_service.dart';
import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import '../widgets/care_notes.dart';
import '../widgets/photo_page.dart';
import '../widgets/primitives.dart';
import '../widgets/section_header.dart';
import '../widgets/species_facts.dart';
import '../widgets/species_photo.dart';
import '../widgets/wishlist_button.dart';
import 'main_shell.dart';

/// A species in the catalog, with a way to add one to your plants. Opens at
/// once and fills in as its details and picture arrive.
class SpeciesDetailScreen extends StatefulWidget {
  final PerenualSpeciesSummary species;

  const SpeciesDetailScreen({super.key, required this.species});

  @override
  State<SpeciesDetailScreen> createState() => _SpeciesDetailScreenState();
}

class _SpeciesDetailScreenState extends State<SpeciesDetailScreen> {
  PerenualSpeciesDetail? _detail;
  bool _loading = true;
  String? _imageUrl;
  String? _credit;

  PerenualSpeciesSummary get _species => widget.species;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = PerenualService();
    var detail =
        _species.id == PerenualSpeciesSummary.unknownId
            ? await service.lookup(_species.scientificName)
            : await service.fetchSpeciesDetail(_species.id);
    if (detail == null) {
      // Offline, or not part of the catalog's free tier: use what was seen
      // last time, if anything.
      detail = await SpeciesCacheService.instance.getCachedDetail(_species.id);
    } else if (_species.id > 0) {
      unawaited(SpeciesCacheService.instance.recordViewed(_species, detail));
    }
    if (!mounted) return;
    final given = detail?.imageUrl ?? _species.thumbnailUrl;
    setState(() {
      _detail = detail;
      _loading = false;
      if (given != null && given.isNotEmpty) _imageUrl = given;
    });
    if (_imageUrl == null &&
        SpeciesLibrary.ready?.photo(_species.scientificName) == null) {
      await _findImage();
    }
  }

  Future<void> _findImage() async {
    final image = await WikimediaImageService().fetchImage(
      _species.scientificName,
    );
    if (image == null || !mounted) return;
    setState(() {
      _imageUrl = image.url;
      // Commons licences require the credit to be shown.
      _credit = image.attribution;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final detail = _detail;
    final common = _species.commonName ?? detail?.commonName;
    final days = detail?.wateringIntervalDays;

    final library = SpeciesLibrary.ready?.photo(_species.scientificName);
    final credit = library?.credit ?? _credit;

    return PhotoPage(
      photo: SpeciesPicture(
        name: _species.scientificName,
        imageUrl: _imageUrl,
        sharp: true,
      ),
      // The licences ask for the photographer to be named.
      caption: credit == null ? null : 'Photo: $credit',
      title: common ?? _species.scientificName,
      subtitle:
          common == null
              ? null
              : Text(
                _species.scientificName,
                style: AppTheme.speciesStyle(context, size: 15),
              ),
      actions: [
        WishlistButton(
          scientificName: _species.scientificName,
          commonName: common,
          imageUrl: _credit == null ? _imageUrl : null,
        ),
      ],
      bottomBar: BottomAction(
        label: 'Add to my plants',
        onPressed:
            () => MainShell.of(context)?.addPlant(
              species: PerenualSpeciesSummary(
                id: _species.id,
                scientificName: _species.scientificName,
                commonName: common,
              ),
            ),
      ),
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Center(child: CircularProgressIndicator.adaptive()),
          )
        else if (detail == null) ...[
          AppCard(
            flat: true,
            bordered: true,
            child: Text(
              "There's no care information for this one yet. You can still "
              'add it and set your own schedule.',
              style: TextStyle(fontSize: 14, height: 1.5, color: p.inkSoft),
            ),
          ),
        ] else ...[
          if (days != null || detail.careInstructions.isNotEmpty) ...[
            const SectionHeader('Care'),
            if (days != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Water about ${intervalLabel(days).toLowerCase()}',
                  style: AppTheme.plantNameStyle(context, size: 18),
                ),
              ),
            CareNotes(detail.careInstructions),
          ],
          Gap.lg,
          const SectionHeader('About'),
          SpeciesFacts(
            species: _species.scientificName,
            description: detail.description,
            family: detail.family,
            origin: detail.origin,
            toxicToPets: detail.poisonousToPets,
            toxicToHumans: detail.poisonousToHumans,
          ),
        ],
      ],
    );
  }
}
