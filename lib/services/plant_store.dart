import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/garden.dart';
import '../models/plant.dart';
import '../models/plant_photo.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import 'auth_service.dart';
import 'notification_service.dart';
import 'plant_repository.dart';

/// The user's plants and Spaces, held once for the whole app.
///
/// Every screen reads from here, so watering a plant on one tab is already
/// true on all the others. Changes show immediately and are written behind;
/// if a write fails the store reloads the truth and [onError] says so.
class PlantStore extends ChangeNotifier {
  PlantStore._();
  static final PlantStore instance = PlantStore._();

  PlantRepository get _repository => PlantRepository();

  List<Plant> _plants = [];
  List<Garden> _spaces = [];
  List<DoneTask> _doneToday = [];
  bool _loaded = false;
  bool _failed = false;
  int _loadId = 0;
  DateTime? _loadedAt;

  /// Shows a message when a write fails. Set by the main shell.
  void Function(String message)? onError;

  List<Plant> get plants => _plants;
  List<Garden> get spaces => _spaces;

  /// Whether a load has finished. Until then nothing should claim to be empty.
  bool get loaded => _loaded;

  /// The first load failed, and there is nothing to show.
  bool get failed => _failed;

  List<DoneTask> get doneToday =>
      _doneToday.where((d) => plant(d.plantId) != null).toList();

  List<CareTask> get tasks => careTasksFor(_plants);

  Plant? plant(String? id) {
    for (final p in _plants) {
      if (p.id == id) return p;
    }
    return null;
  }

  Garden? space(String? id) {
    for (final s in _spaces) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<Plant> plantsIn(String spaceId) =>
      _plants.where((p) => p.gardenId == spaceId).toList();

  /// Loads again if it has been a while, or it's a new day. Coming back to the
  /// app after a glance at a message doesn't need every plant read again.
  Future<void> loadIfStale() async {
    final at = _loadedAt;
    final now = DateTime.now();
    if (at != null &&
        now.difference(at) < const Duration(minutes: 10) &&
        at.day == now.day) {
      return;
    }
    await load();
  }

  Future<void> load() async {
    final id = ++_loadId;
    try {
      // Usually done at launch, but that needs a connection the first time.
      await AuthService.instance.ensureSignedIn();
      if (!_loaded) await _showSaved(id);
      final snapshot = await _repository.getHubSnapshot();
      final done = await _repository
          .getCareSince(_startOfToday())
          .catchError((Object e) => <DoneTask>[]);
      if (id != _loadId) return;
      _plants = snapshot.plants;
      _spaces = snapshot.spaces;
      _doneToday = done;
      _failed = false;
      _loadedAt = DateTime.now();
      _syncReminders();
    } catch (e) {
      debugPrint('Failed to load plants: $e');
      if (id != _loadId) return;
      // Keep showing what we have; only an empty screen needs an error.
      _failed = _plants.isEmpty && _spaces.isEmpty;
    }
    _loaded = true;
    notifyListeners();
  }

  /// Shows this phone's own copy while the server is asked for the latest. An
  /// empty copy says nothing: this may be a new phone.
  Future<void> _showSaved(int id) async {
    try {
      final snapshot = await _repository.getHubSnapshot(saved: true);
      if (snapshot.plants.isEmpty) return;
      final done = await _repository.getCareSince(_startOfToday(), saved: true);
      if (id != _loadId) return;
      _plants = snapshot.plants;
      _spaces = snapshot.spaces;
      _doneToday = done;
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Nothing saved to show yet: $e');
    }
  }

  /// Forgets everything, for when a different account signs in.
  void reset() {
    _loadId++;
    _loadedAt = null;
    _plants = [];
    _spaces = [];
    _doneToday = [];
    _loaded = false;
    _failed = false;
    notifyListeners();
  }

  /// Where the newest plant went, which is the likeliest place for the next.
  Garden? get usualSpace {
    final newest = _plants
        .where((p) => space(p.gardenId) != null)
        .fold<Plant?>(
          null,
          (a, b) =>
              a == null || (b.createdAt ?? '').compareTo(a.createdAt ?? '') > 0
                  ? b
                  : a,
        );
    return space(newest?.gardenId) ?? _spaces.firstOrNull;
  }

  // --- Care -----------------------------------------------------------------

  /// Records [tasks] as done now. The returned function takes it all back.
  VoidCallback complete(List<CareTask> tasks) {
    final now = DateTime.now();
    final items = [
      for (final t in tasks)
        (plant: plant(t.plant.id) ?? t.plant, kind: t.kind),
    ];
    final write = _repository.recordCare([
      for (final (:plant, :kind) in items)
        (plant: plant, kind: kind, gaps: kind.gapsAfter(plant, now)[kind.name]),
    ], now);
    final undo = <CareUndo>[];
    for (final (i, (:plant, :kind)) in items.indexed) {
      final CareUndo u = (
        plantId: plant.id!,
        kind: kind,
        logId: write.logIds[i],
        previous: kind.lastPerformed(plant),
        snoozedUntil: plant.snoozes[kind.name],
        gaps: plant.gaps,
      );
      undo.add(u);
      _replace(kind.withPerformed(plant, now));
      _doneToday = [
        (logId: u.logId, plantId: u.plantId, kind: kind, undo: u),
        ..._doneToday,
      ];
    }
    _changed();
    _guard(write.done);
    return () => takeBack(undo);
  }

  /// Puts things marked as done back to how they were. Anything already taken
  /// back is left alone.
  void takeBack(List<CareUndo> items) {
    final still = {for (final d in _doneToday) d.logId};
    final undo = items.where((u) => still.contains(u.logId)).toList();
    if (undo.isEmpty) return;
    for (final u in undo) {
      final current = plant(u.plantId);
      if (current != null) _replace(_restored(current, u));
    }
    final gone = {for (final u in undo) u.logId};
    _doneToday = _doneToday.where((d) => !gone.contains(d.logId)).toList();
    _changed();
    _guard(_repository.undoCare(undo));
  }

  /// What taking [done] back needs, or null if it can't be: only the latest
  /// time a job was done says what came before it.
  CareUndo? undoFor(DoneTask done) {
    final latest = doneToday.firstWhere(
      (d) => d.plantId == done.plantId && d.kind == done.kind,
      orElse: () => done,
    );
    return latest.logId == done.logId ? done.undo : null;
  }

  /// Puts a task off until [days] from today.
  void snooze(CareTask task, int days) {
    final current = plant(task.plant.id);
    if (current == null) return;
    final now = DateTime.now();
    final until =
        DateTime(now.year, now.month, now.day + days).toIso8601String();
    final snoozes = {...current.snoozes, task.kind.name: until};
    _replace(current.copyWith(snoozes: snoozes));
    _changed();
    _guard(_repository.setSnoozes(current.id!, snoozes));
  }

  /// Plants whose schedule doesn't match how often they really get their care,
  /// with what would.
  List<({Plant plant, CareKind kind, int days})> get suggestions => [
    for (final p in _plants)
      for (final kind in CareKind.values)
        if (kind.suggestInterval(p) case final days?)
          (plant: p, kind: kind, days: days),
  ];

  /// Changes how often [kind] is due, or with null [days] keeps it as it is.
  /// Either way what was learned so far is settled, so it isn't asked again
  /// until there is something new to go on.
  void answerSuggestion(Plant target, CareKind kind, int? days) {
    final current = plant(target.id);
    if (current == null) return;
    _replace(
      Plant.fromMap({
        ...current.toMap(),
        if (days != null) kind.intervalField: days,
        'gaps': {...current.gaps}..remove(kind.name),
      }, id: current.id),
    );
    _changed();
    _guard(
      days == null
          ? _repository.clearGaps(current.id!, kind)
          : _repository.setInterval(current.id!, kind, days),
    );
  }

  // --- Plants ---------------------------------------------------------------

  /// Adds or replaces a plant that has already been saved.
  void put(Plant saved) {
    if (plant(saved.id) == null) {
      _plants = [..._plants, saved];
    } else {
      _replace(saved);
    }
    _changed();
  }

  /// Uploads [photo] and makes it the plant's cover. The plant shows it from
  /// this phone right away.
  Future<PlantPhoto> addPhoto(String plantId, File photo) async {
    final before = plant(plantId);
    if (before != null) put(before.copyWith(imagePath: photo.path));
    final added = await _repository.addPhoto(plantId, photo);
    final current = plant(plantId);
    if (current != null) {
      put(current.copyWith(photoUrl: added.photoUrl, imagePath: photo.path));
    }
    return added;
  }

  /// Same, for a photo picked while filling in a form: nobody waits for it.
  Future<void> uploadPhoto(String plantId, File photo) async {
    try {
      await addPhoto(plantId, photo);
    } catch (e) {
      debugPrint('Photo upload failed: $e');
      onError?.call(
        "The photo couldn't be backed up, so it's only on this phone for now.",
      );
    }
  }

  /// Records that the plant's cover changed. Null clears it.
  void setCover(String plantId, String? photoUrl) {
    final current = plant(plantId);
    if (current == null) return;
    final map = {...current.toMap(), 'photoUrl': photoUrl, 'imagePath': ''};
    put(Plant.fromMap(map, id: plantId));
  }

  Future<void> deletePlant(Plant target) async {
    await _repository.deletePlant(target.id!);
    _plants = _plants.where((p) => p.id != target.id).toList();
    _changed();
  }

  // --- Spaces ---------------------------------------------------------------

  Future<Garden> addSpace(String name) async {
    final id = await _repository.insertGarden(Garden(name: name));
    final space = Garden(id: id, name: name);
    _spaces = [..._spaces, space]..sort(_byName);
    notifyListeners();
    return space;
  }

  Future<void> renameSpace(Garden target, String name) async {
    final renamed = Garden(id: target.id, name: name);
    await _repository.updateGarden(renamed);
    _spaces = [for (final s in _spaces) s.id == target.id ? renamed : s]
      ..sort(_byName);
    notifyListeners();
  }

  /// Deletes a Space, moving its plants to [moveTo].
  Future<void> deleteSpace(Garden target, {required Garden moveTo}) async {
    await _repository.deleteGarden(target.id!, moveTo: moveTo.id!);
    _plants = [
      for (final p in _plants)
        p.gardenId == target.id ? p.copyWith(gardenId: moveTo.id) : p,
    ];
    _spaces = _spaces.where((s) => s.id != target.id).toList();
    _changed();
  }

  // --- Internals ------------------------------------------------------------

  static int _byName(Garden a, Garden b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());

  static DateTime _startOfToday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _replace(Plant updated) {
    _plants = [for (final p in _plants) p.id == updated.id ? updated : p];
  }

  Plant _restored(Plant current, CareUndo u) {
    // copyWith can't set a field back to null, so go through the map.
    final map = current.toMap();
    map[u.kind.lastPerformedField] = u.previous;
    map['snoozes'] = {
      ...current.snoozes,
      if (u.snoozedUntil != null) u.kind.name: u.snoozedUntil!,
    };
    map['gaps'] =
        {...current.gaps}
          ..remove(u.kind.name)
          ..addAll({
            if (u.gaps[u.kind.name] case final before?) u.kind.name: before,
          });
    return Plant.fromMap(map, id: current.id);
  }

  void _changed() {
    notifyListeners();
    _syncReminders();
  }

  void _syncReminders() => unawaited(NotificationService().sync(_plants));

  Future<void> _guard(Future<void> write) async {
    try {
      await write;
    } catch (e) {
      debugPrint('Failed to save a change: $e');
      onError?.call('Could not save that. Please try again.');
      await load();
    }
  }
}
