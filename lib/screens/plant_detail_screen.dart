import 'package:flutter/material.dart';

import '../models/care_log_entry.dart';
import '../models/journal_entry.dart';
import '../models/plant.dart';
import '../models/plant_photo.dart';
import '../services/perenual_service.dart';
import '../services/plant_repository.dart';
import '../services/plant_store.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import '../utils/app_page_route.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import '../utils/friendly_date.dart';
import '../utils/permanent_image.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/care_task_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/care_notes.dart';
import '../widgets/foliage.dart';
import '../widgets/growth_photos.dart';
import '../widgets/photo_page.dart';
import '../widgets/schedule_suggestion.dart';
import '../widgets/photo_picker.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/section_header.dart';
import '../widgets/species_facts.dart';
import 'plant_form_screen.dart';

/// One plant: its care, its journal, and what it is.
class PlantDetailScreen extends StatefulWidget {
  final String plantId;

  const PlantDetailScreen({super.key, required this.plantId});

  @override
  State<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends State<PlantDetailScreen> {
  static const _historyShown = 5;

  final _repository = PlantRepository();
  int _tab = 0;
  List<PlantPhoto> _photos = const [];
  List<CareLogEntry> _history = const [];
  List<JournalEntry> _notes = const [];
  PerenualSpeciesDetail? _library;
  bool _showAllHistory = false;
  bool _uploading = false;

  PlantStore get _store => PlantStore.instance;
  Plant? get _plant => _store.plant(widget.plantId);

  /// What the loaded sections were loaded for; see [_onStoreChanged].
  String? _seenSpecies;
  String? _seenPhoto;
  Map<CareKind, String?> _seenCare = const {};

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _remember();
    _loadPhotos();
    _loadHistory();
    _loadNotes();
    _loadFacts();
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  Map<CareKind, String?> _care(Plant plant) => {
    for (final kind in CareKind.values) kind: kind.lastPerformed(plant),
  };

  void _remember() {
    final plant = _plant;
    if (plant == null) return;
    _seenSpecies = plant.species;
    _seenPhoto = plant.photoUrl;
    _seenCare = _care(plant);
  }

  /// Reloads just the section a change affects.
  void _onStoreChanged() {
    final plant = _plant;
    if (!mounted) return;
    if (plant != null) {
      if (plant.photoUrl != _seenPhoto) _loadPhotos();
      if (plant.species != _seenSpecies) _loadFacts();
      if (CareKind.values.any((k) => k.lastPerformed(plant) != _seenCare[k])) {
        _loadHistory();
      }
      _remember();
    }
    setState(() {});
  }

  /// Each section loads by itself, so one failing costs only that section.
  Future<void> _section<T>(
    Future<T> Function() load,
    void Function(T value) show,
  ) async {
    try {
      final value = await load();
      if (mounted) setState(() => show(value));
    } catch (e) {
      debugPrint('Failed to load part of a plant: $e');
    }
  }

  Future<void> _loadPhotos() =>
      _section(() => _repository.getPhotos(widget.plantId), (v) => _photos = v);

  Future<void> _loadHistory() => _section(
    () => _repository.getCareHistory(widget.plantId),
    (v) => _history = v,
  );

  Future<void> _loadNotes() => _section(
    () => _repository.getJournalEntries(widget.plantId),
    (v) => _notes = v,
  );

  /// Fills in facts for plants saved before they were stored on the plant.
  Future<void> _loadFacts() => _section(
    () async => (await SpeciesLibrary.load()).lookup(_plant?.species ?? ''),
    (v) => _library = v,
  );

  // --- Actions --------------------------------------------------------------

  Future<void> _edit() => Navigator.of(
    context,
    rootNavigator: true,
  ).push(appRoute<Object?>(PlantFormScreen(plant: _plant)));

  Future<void> _delete() async {
    final plant = _plant!;
    final confirmed = await showAppConfirm(
      context,
      title: 'Delete ${plant.name}?',
      message:
          'Its photos, notes and care history go too. This cannot be undone.',
      confirmLabel: 'Delete plant',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await _store.deletePlant(plant);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Failed to delete a plant: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't delete this plant.", error: true);
      }
    }
  }

  Future<void> _menu() async {
    final choice = await showAppActionSheet<String>(
      context,
      title: _plant!.name,
      actions: const [
        AppSheetAction(icon: ThicketIcons.edit, label: 'Edit', value: 'edit'),
        AppSheetAction(
          icon: ThicketIcons.trash,
          label: 'Delete plant',
          value: 'delete',
          destructive: true,
        ),
      ],
    );
    if (!mounted) return;
    if (choice == 'edit') await _edit();
    if (choice == 'delete') await _delete();
  }

  Future<void> _addPhoto() async {
    final choice = await choosePhoto(context, title: 'Add a photo');
    if (choice?.file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final file = await ensurePermanentPlantImage(choice!.file!);
      await _store.addPhoto(widget.plantId, file);
    } catch (e) {
      debugPrint('Failed to add a photo: $e');
      if (mounted) {
        showAppSnack(
          context,
          "Couldn't add that photo. Check your connection.",
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _onPhoto(PlantPhoto photo, PhotoAction action) async {
    try {
      switch (action) {
        case PhotoAction.cover:
          await _repository.setCoverPhoto(widget.plantId, photo);
          _store.setCover(widget.plantId, photo.photoUrl);
        case PhotoAction.delete:
          await _repository.deletePhoto(widget.plantId, photo);
          if (!mounted) return;
          setState(
            () => _photos = _photos.where((p) => p.id != photo.id).toList(),
          );
          if (_plant?.photoUrl == photo.photoUrl) {
            _store.setCover(
              widget.plantId,
              _photos.isEmpty ? null : _photos.first.photoUrl,
            );
          }
      }
    } catch (e) {
      debugPrint('Failed to change a photo: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't change that photo.", error: true);
      }
    }
  }

  Future<void> _addNote() async {
    final text = await showAppPrompt(
      context,
      title: 'New note',
      hintText: 'What did you notice or change?',
      maxLines: 4,
    );
    if (text == null) return;
    try {
      final note = await _repository.addJournalEntry(widget.plantId, text);
      if (mounted) setState(() => _notes = [note, ..._notes]);
    } catch (e) {
      debugPrint('Failed to add a note: $e');
      if (mounted) showAppSnack(context, "Couldn't save that.", error: true);
    }
  }

  Future<void> _deleteNote(JournalEntry note) async {
    final confirmed = await showAppConfirm(
      context,
      title: 'Delete this note?',
      message: note.text,
      confirmLabel: 'Delete note',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _repository.deleteJournalEntry(widget.plantId, note.id);
      if (mounted) {
        setState(() => _notes = _notes.where((n) => n.id != note.id).toList());
      }
    } catch (e) {
      debugPrint('Failed to delete a note: $e');
      if (mounted) showAppSnack(context, "Couldn't delete that.", error: true);
    }
  }

  // --- Tabs -----------------------------------------------------------------

  /// How far each kind of care is from being due, and the way to record it.
  Widget _gauges(Plant plant, Map<CareKind, CareTask> tasks) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final kind in CareKind.values)
          if (tasks[kind] case final task?)
            Expanded(
              child: Semantics(
                button: true,
                label: '${kind.label}: ${kind.dueText(plant)}',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap:
                      () => showCareTaskSheet(
                        context,
                        task,
                        linkLabel: 'Change schedule',
                        onLink: _edit,
                      ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        LeafGauge(
                          level: kind.level(plant),
                          color: task.isOverdue ? p.coral : kind.color(p),
                          icon: kind.icon,
                          size: tasks.length > 3 ? 82 : 94,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          kind.label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          kind.dueText(plant),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                task.isDue ? FontWeight.w600 : FontWeight.w400,
                            color: task.isOverdue ? p.coral : p.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  List<Widget> _careTab(Plant plant) {
    final p = context.palette;
    final tasks = {
      for (final t in careTasksFor([plant])) t.kind: t,
    };
    final due = [
      for (final t in tasks.values)
        if (t.isDue) t,
    ];
    final history =
        _showAllHistory ? _history : _history.take(_historyShown).toList();

    return [
      if (tasks.isEmpty)
        AppCard(
          onTap: _edit,
          child: Text(
            'No care is scheduled. Set how often to water it and Thicket will '
            'remind you.',
            style: TextStyle(fontSize: 14, height: 1.5, color: p.inkSoft),
          ),
        )
      else ...[
        _gauges(plant, tasks),
        const SizedBox(height: 10),
        if (due.isNotEmpty)
          FilledButton(
            onPressed: () => completeTasks(context, due),
            child: Text(
              due.length == 1
                  ? 'Mark as ${due.first.kind.pastTense.toLowerCase()}'
                  : due.length == 2
                  ? 'Mark both done'
                  : 'Mark all ${due.length} done',
            ),
          ),
        for (final kind in CareKind.values)
          if (kind.suggestInterval(plant) case final days?)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: ScheduleSuggestion(plant: plant, kind: kind, days: days),
            ),
        Gap.lg,
        SectionHeader(
          'Schedule',
          action: SectionAction(label: 'Change', icon: null, onPressed: _edit),
          padding: const EdgeInsets.only(bottom: 2),
        ),
        for (final kind in CareKind.values)
          if (tasks[kind] != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(kind.icon, size: 19, color: kind.color(p)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      kind.label,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  Text(
                    intervalLabel(kind.intervalDays(plant)),
                    style: TextStyle(fontSize: 14, color: p.inkSoft),
                  ),
                ],
              ),
            ),
      ],
      if (plant.careInstructions.isNotEmpty) ...[
        Gap.lg,
        const SectionHeader('Care notes'),
        CareNotes(plant.careInstructions),
      ],
      if (_history.isNotEmpty) ...[
        Gap.lg,
        const SectionHeader('History', padding: EdgeInsets.only(bottom: 2)),
        for (final entry in history)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(
                  CareKindInfo.fromLogType(entry.type).icon,
                  size: 19,
                  color: CareKindInfo.fromLogType(entry.type).color(p),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    CareKindInfo.fromLogType(entry.type).pastTense,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                Text(
                  friendlyDate(entry.timestamp),
                  style: TextStyle(fontSize: 14, color: p.inkSoft),
                ),
              ],
            ),
          ),
        if (_history.length > _historyShown)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed:
                  () => setState(() => _showAllHistory = !_showAllHistory),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(
                _showAllHistory ? 'Show less' : 'Show all ${_history.length}',
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> _journalTab(Plant plant) {
    final p = context.palette;
    final quiet = TextStyle(fontSize: 14, height: 1.5, color: p.inkSoft);
    return [
      SectionHeader(
        'Photos',
        action:
            _uploading
                ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                )
                : SectionAction(label: 'Add photo', onPressed: _addPhoto),
      ),
      if (_photos.isEmpty)
        Text('Add one now and then to see how it grows.', style: quiet)
      else
        GrowthPhotos(
          photos: _photos,
          coverUrl: plant.photoUrl,
          onAction: _onPhoto,
        ),
      Gap.lg,
      SectionHeader(
        'Notes',
        action: SectionAction(label: 'Add note', onPressed: _addNote),
      ),
      if (_notes.isEmpty)
        Text(
          'Moved it, repotted it, spotted a new leaf? Write it down here.',
          style: quiet,
        )
      else
        RowCard(
          dividerIndent: 16,
          children: [
            for (final note in _notes)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            friendlyDate(note.createdAt),
                            style: TextStyle(fontSize: 12.5, color: p.inkSoft),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            note.text,
                            style: const TextStyle(fontSize: 14.5, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _deleteNote(note),
                      tooltip: 'Delete note',
                      icon: Icon(
                        ThicketIcons.trash,
                        size: 19,
                        color: p.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
    ];
  }

  List<Widget> _aboutTab(Plant plant) {
    return [
      SectionHeader(
        'Species',
        action: SectionAction(label: 'Change', icon: null, onPressed: _edit),
      ),
      Text(plant.species, style: AppTheme.speciesStyle(context, size: 17)),
      Gap.md,
      SpeciesFacts(
        species: plant.species,
        description: plant.speciesDescription ?? _library?.description,
        family: plant.speciesFamily ?? _library?.family,
        origin: plant.speciesOrigin ?? _library?.origin,
        toxicToPets: plant.poisonousToPets ?? _library?.poisonousToPets,
        toxicToHumans: plant.poisonousToHumans ?? _library?.poisonousToHumans,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final plant = _plant;
    if (plant == null) {
      return Scaffold(
        appBar: const TopBar(title: ''),
        body:
            _store.loaded
                ? const EmptyState(
                  icon: ThicketIcons.plants,
                  title: 'This plant is gone',
                  message: 'It was deleted, here or on another phone.',
                )
                : const Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    final space = _store.space(plant.gardenId);
    final own = (plant.photoUrl ?? '').isNotEmpty || plant.imagePath.isNotEmpty;
    final library = own ? null : SpeciesLibrary.ready?.photo(plant.species);
    return PhotoPage(
      photo: PlantThumbnail(
        plant: plant,
        size: double.infinity,
        borderRadius: BorderRadius.zero,
        sharp: true,
      ),
      caption: library == null ? null : 'Library photo: ${library.credit}',
      title: plant.name,
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: plant.species,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
            if (space != null) TextSpan(text: ' · ${space.name}'),
          ],
        ),
        style: TextStyle(fontSize: 15, color: context.palette.inkSoft),
      ),
      actions: [
        RoundButton(icon: ThicketIcons.more, tooltip: 'More', onTap: _menu),
      ],
      children: [
        SegmentedTabs(
          labels: const ['Care', 'Journal', 'About'],
          selected: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 22),
        ...switch (_tab) {
          0 => _careTab(plant),
          1 => _journalTab(plant),
          _ => _aboutTab(plant),
        },
      ],
    );
  }
}
