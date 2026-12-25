import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/plant.dart';
import '../services/perenual_service.dart';
import '../services/plant_repository.dart';
import '../services/plant_store.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../utils/care_kind.dart';
import '../utils/haptics.dart';
import '../utils/permanent_image.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/top_bar.dart';
import '../widgets/inset_group.dart';
import '../widgets/interval_picker.dart';
import '../widgets/photo_field.dart';
import '../widgets/pet_warning.dart';
import '../widgets/photo_picker.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/species_photo.dart';
import 'add_plant_screen.dart';
import '../styles/thicket_icons.dart';

/// Answers to "when was it last watered?", in days ago. Null is "not sure",
/// which has the plant checked today.
const _lastWateredChoices = <(String, int?)>[
  ('Today', 0),
  ('Yesterday', 1),
  ('A few days ago', 3),
  ('About a week ago', 7),
  ('Not sure', null),
];

/// A plant's details: the second step of adding one, and the way to edit one.
/// Returns the saved [Plant].
class PlantFormScreen extends StatefulWidget {
  /// The plant to edit, or null to add one.
  final Plant? plant;

  final String? species;
  final String? commonName;
  final File? photo;
  final String? spaceId;

  /// What it is already called, for a cutting.
  final String? nickname;

  const PlantFormScreen({
    super.key,
    this.plant,
    this.species,
    this.commonName,
    this.photo,
    this.spaceId,
    this.nickname,
  }) : assert(plant != null || species != null);

  @override
  State<PlantFormScreen> createState() => _PlantFormScreenState();
}

class _PlantFormScreenState extends State<PlantFormScreen> {
  /// Where the last plant went, so adding a roomful doesn't mean picking the
  /// room every time.
  static String? _lastSpaceId;

  final _name = TextEditingController();
  final _notes = TextEditingController();

  late String _species = widget.plant?.species ?? widget.species!;
  late String? _commonName = widget.commonName;
  late File? _newPhoto = widget.photo;
  bool _photoRemoved = false;
  String? _spaceId;
  final Map<CareKind, int?> _intervals = {};
  int _lastWatered = 0;

  /// Reference facts for the species, once looked up.
  PerenualSpeciesDetail? _facts;
  bool _speciesChanged = false;
  bool _lookingUp = false;

  /// Things typed or picked here are never overwritten by a lookup.
  bool _waterChosen = false;
  bool _notesEdited = false;
  bool _saving = false;

  PlantStore get _store => PlantStore.instance;
  bool get _adding => widget.plant == null;

  @override
  void initState() {
    super.initState();
    final plant = widget.plant;
    if (plant != null) {
      _name.text = plant.name;
      _notes.text = plant.careInstructions;
      _spaceId = plant.gardenId;
      for (final kind in CareKind.values) {
        _intervals[kind] = kind.intervalDays(plant);
      }
      _findCommonName();
    } else {
      _name.text = widget.nickname ?? '';
      _intervals[CareKind.water] = 7;
      _spaceId = widget.spaceId ?? _lastSpaceId;
      _lookUp();
    }
    if (_store.space(_spaceId) == null) {
      _spaceId = _store.usualSpace?.id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _findCommonName() async {
    final found = (await SpeciesLibrary.load()).find(_species);
    if (mounted && !_speciesChanged) {
      setState(() => _commonName = found?.commonName);
    }
  }

  Future<void> _lookUp() async {
    final species = _species;
    setState(() => _lookingUp = true);
    final facts = await PerenualService().lookup(species);
    if (!mounted || species != _species) return;
    setState(() {
      _lookingUp = false;
      _facts = facts;
      _commonName ??= facts?.commonName;
      if (facts == null) return;
      if (!_waterChosen && facts.wateringIntervalDays != null) {
        _intervals[CareKind.water] = facts.wateringIntervalDays;
      }
      if (!_notesEdited) _notes.text = facts.careInstructions;
    });
  }

  Future<void> _changePhoto() async {
    final choice = await choosePhoto(
      context,
      title: 'Plant photo',
      canRemove: _hasPhoto,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _newPhoto = choice.file;
      _photoRemoved = choice.remove;
    });
  }

  bool get _hasPhoto =>
      _newPhoto != null ||
      (!_photoRemoved &&
          widget.plant != null &&
          (widget.plant!.photoUrl != null ||
              widget.plant!.imagePath.isNotEmpty));

  Future<void> _changeSpecies() async {
    final choice = await Navigator.push<SpeciesChoice>(
      context,
      appRoute(const AddPlantScreen(choosing: true)),
    );
    if (choice == null || !mounted) return;
    setState(() {
      // A plant still called by its old species name should follow along.
      final old = _commonName ?? _species;
      if (_name.text.trim() == old || _name.text.trim() == _species) {
        _name.text = choice.commonName ?? choice.species;
      }
      _species = choice.species;
      _commonName = choice.commonName;
      _speciesChanged = true;
      _facts = null;
      if (choice.photo != null) _newPhoto = choice.photo;
      // New species, new advice - but leave notes written by hand alone.
      if (widget.plant == null) return;
      _notesEdited = _notesEdited || !_looksGenerated(_notes.text);
      _waterChosen = false;
    });
    await _lookUp();
  }

  /// Whether [notes] is library text rather than something the user wrote.
  static bool _looksGenerated(String notes) =>
      notes.trim().isEmpty || notes.startsWith('Watering: ');

  Future<void> _pickSpace() async {
    const create = '+';
    final choice = await showAppActionSheet<String>(
      context,
      title: 'Which space is it in?',
      actions: [
        for (final s in _store.spaces)
          AppSheetAction(
            icon:
                s.id == _spaceId
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
            label: s.name,
            value: s.id!,
          ),
        const AppSheetAction(
          icon: ThicketIcons.add,
          label: 'New space',
          value: create,
        ),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice != create) {
      setState(() => _spaceId = choice);
      return;
    }
    final name = await showAppPrompt(
      context,
      title: 'New space',
      hintText: 'Living room, balcony…',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    try {
      final space = await _store.addSpace(name);
      if (mounted) setState(() => _spaceId = space.id);
    } catch (e) {
      debugPrint('Failed to create a Space: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't create that space.", error: true);
      }
    }
  }

  Future<void> _pickLastWatered() async {
    final choice = await showAppActionSheet<int>(
      context,
      title: 'When was it last watered?',
      message: 'So the first reminder comes on the right day.',
      actions: [
        for (final (i, (label, _)) in _lastWateredChoices.indexed)
          AppSheetAction(
            icon:
                i == _lastWatered
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
            label: label,
            value: i,
          ),
      ],
    );
    if (choice != null) setState(() => _lastWatered = choice);
  }

  Future<void> _pickSchedule(CareKind kind) async {
    final picked = await pickInterval(
      context,
      kind: kind,
      current: _intervals[kind],
    );
    if (picked == null) return;
    setState(() {
      _intervals[kind] = picked.$1;
      if (kind == CareKind.water) _waterChosen = true;
    });
  }

  /// The plant as filled in here, on top of whatever is saved now.
  Plant _build({required String spaceId, required String imagePath}) {
    final before = _store.plant(widget.plant?.id) ?? widget.plant;
    final now = DateTime.now();
    final typed = _name.text.trim();

    final last = <CareKind, String?>{
      for (final kind in CareKind.values)
        kind: before == null ? null : kind.lastPerformed(before),
    };
    if (_adding) {
      final daysAgo = _lastWateredChoices[_lastWatered].$2;
      if (daysAgo != null) {
        last[CareKind.water] =
            DateTime(
              now.year,
              now.month,
              now.day - daysAgo,
              now.hour,
              now.minute,
            ).toIso8601String();
      }
    }
    for (final kind in CareKind.values) {
      // A schedule that has just been switched on counts from today.
      final wasOff = before == null || kind.intervalDays(before) == null;
      if (_intervals[kind] != null && wasOff && kind != CareKind.water) {
        last[kind] ??= now.toIso8601String();
      }
    }

    // Built as a map because copyWith can't set a field back to null.
    return Plant.fromMap({
      ...?before?.toMap(),
      'name': typed.isEmpty ? (_commonName ?? _species) : typed,
      'species': _species,
      'careInstructions': _notes.text.trim(),
      'gardenId': spaceId,
      'createdAt': before?.createdAt ?? now.toIso8601String(),
      'imagePath': imagePath,
      if (_photoRemoved) 'photoUrl': null,
      'wateringIntervalDays': _intervals[CareKind.water],
      'fertilizingIntervalDays': _intervals[CareKind.feed],
      'repottingIntervalDays': _intervals[CareKind.repot],
      'pruningIntervalDays': _intervals[CareKind.prune],
      for (final kind in CareKind.values) kind.lastPerformedField: last[kind],
      // A schedule set by hand is an answer; learn afresh from here.
      'gaps': {
        for (final kind in CareKind.values)
          if (before != null && kind.intervalDays(before) == _intervals[kind])
            if (before.gaps[kind.name] case final gaps?) kind.name: gaps,
      },
      if (_adding || _speciesChanged) ...{
        'speciesDescription': _facts?.description,
        'speciesOrigin': _facts?.origin,
        'speciesFamily': _facts?.family,
        'speciesImageUrl': _facts?.imageUrl,
        'poisonousToHumans': _facts?.poisonousToHumans,
        'poisonousToPets': _facts?.poisonousToPets,
      },
    }, id: before?.id);
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    try {
      final repository = PlantRepository();
      final photo =
          _newPhoto == null
              ? null
              : await ensurePermanentPlantImage(_newPhoto!);
      final spaceId = _spaceId ?? await repository.getOrCreateDefaultGardenId();

      var plant = _build(
        spaceId: spaceId,
        imagePath:
            photo?.path ??
            (_photoRemoved
                ? ''
                : _store.plant(widget.plant?.id)?.imagePath ??
                    widget.plant?.imagePath ??
                    ''),
      );
      if (_adding) {
        plant = plant.copyWith(id: await repository.insertPlant(plant));
        if (plant.lastWatered != null) {
          unawaited(
            repository
                .logCareEvent(plant.id!, plant.lastWatered!)
                .catchError((Object e) => debugPrint('Care log failed: $e')),
          );
        }
      } else {
        await repository.updatePlant(plant);
      }

      _lastSpaceId = spaceId;
      _store.put(plant);
      if (_store.space(spaceId) == null) unawaited(_store.load());
      if (photo != null) unawaited(_store.uploadPhoto(plant.id!, photo));

      if (!mounted) return;
      Haptics.medium();
      Navigator.pop(context, plant);
    } catch (e) {
      debugPrint('Failed to save plant: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(
        context,
        "Couldn't save this plant. Check your connection and try again.",
        error: true,
      );
    }
  }

  Widget? _photo() {
    if (_newPhoto != null) {
      return Image.file(
        _newPhoto!,
        fit: BoxFit.cover,
        cacheWidth: 1080,
        errorBuilder:
            (_, __, ___) => BotanicalPlaceholder(seed: _species.hashCode),
      );
    }
    if (!_hasPhoto) return null;
    return PlantThumbnail(
      plant: widget.plant!,
      size: double.infinity,
      borderRadius: BorderRadius.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fallbackName = _commonName ?? _species;

    return Scaffold(
      appBar: TopBar(title: _adding ? 'Plant details' : 'Edit plant'),
      bottomNavigationBar: BottomAction(
        label: _adding ? 'Add plant' : 'Save changes',
        busy: _saving,
        onPressed: _save,
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 18),
            child: PhotoField(
              photo: _photo(),
              placeholder:
                  SpeciesLibrary.ready?.photo(_species) == null
                      ? null
                      : SpeciesPicture(name: _species, sharp: true),
              onTap: _changePhoto,
            ),
          ),
          InsetGroup(
            dividerIndent: 56,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    hintText: 'Nickname (or "$fallbackName")',
                  ),
                ),
              ),
              AppRow(
                leading: const IconTile(ThicketIcons.plants, size: 28),
                title: _commonName ?? _species,
                subtitle: _commonName == null ? 'Species' : _species,
                subtitleItalic: _commonName != null,
                trailing:
                    _lookingUp
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator.adaptive(
                            strokeWidth: 2,
                          ),
                        )
                        : Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.fern,
                          ),
                        ),
                onTap: _changeSpecies,
              ),
              InsetRow(
                icon: ThicketIcons.space,
                title: 'Space',
                value:
                    _store.space(_spaceId)?.name ??
                    PlantRepository.defaultGardenName,
                onTap: _pickSpace,
              ),
            ],
          ),
          PetWarning(
            species: _species,
            toxic: _facts?.poisonousToPets,
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 18),
          ),
          InsetGroup(
            header: 'Care schedule',
            dividerIndent: 56,
            children: [
              for (final kind in CareKind.values) ...[
                InsetRow(
                  icon: kind.icon,
                  iconColor: kind.color(p),
                  title: kind.label,
                  value: intervalLabel(_intervals[kind]),
                  onTap: () => _pickSchedule(kind),
                ),
                if (_adding &&
                    kind == CareKind.water &&
                    _intervals[kind] != null)
                  InsetRow(
                    icon: ThicketIcons.clock,
                    iconColor: kind.color(p),
                    title: 'Last watered',
                    value: _lastWateredChoices[_lastWatered].$1,
                    onTap: _pickLastWatered,
                  ),
              ],
            ],
          ),
          InsetGroup(
            header: 'Care notes',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: TextField(
                  controller: _notes,
                  onChanged: (_) => _notesEdited = true,
                  maxLines: null,
                  minLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isCollapsed: true,
                    hintText: 'Light, soil, quirks: anything worth remembering',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
