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

/// Something already done today.
typedef DoneTask = ({String logId, String plantId, CareKind kind});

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

  Future<void> load() async {
    final id = ++_loadId;
    try {
      // Usually done at launch, but that needs a connection the first time.
      await AuthService.instance.ensureSignedIn();
      final snapshot = await _repository.getHubSnapshot();
      final done = await _repository
          .getCareSince(_startOfToday())
          .catchError((Object e) => <DoneTask>[]);
      if (id != _loadId) return;
      _plants = snapshot.plants;
      _spaces = snapshot.spaces;
      _doneToday = done;
      _failed = false;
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

  /// Forgets everything, for when a different account signs in.
  void reset() {
    _loadId++;
    _plants = [];
    _spaces = [];
    _doneToday = [];
    _loaded = false;
    _failed = false;
    notifyListeners();
  }

  // --- Care -----------------------------------------------------------------

  /// Records [tasks] as done now. The returned function takes it all back.
  VoidCallback complete(List<CareTask> tasks) {
    final now = DateTime.now();
    final write = _repository.recordCare([
      for (final t in tasks) (plantId: t.plant.id!, kind: t.kind),
    ], now);
    final undo = <CareUndo>[];
    for (var i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      final before = plant(task.plant.id) ?? task.plant;
      undo.add((
        plantId: before.id!,
        kind: task.kind,
        logId: write.logIds[i],
        previous: task.kind.lastPerformed(before),
        snoozedUntil: before.snoozes[task.kind.name],
      ));
      _replace(task.kind.withPerformed(before, now));
      _doneToday = [
        (logId: write.logIds[i], plantId: before.id!, kind: task.kind),
        ..._doneToday,
      ];
    }
    _changed();
    _guard(write.done);

    return () {
      for (final u in undo) {
        final current = plant(u.plantId);
        if (current != null) _replace(_restored(current, u));
        _doneToday = _doneToday.where((d) => d.logId != u.logId).toList();
      }
      _changed();
      _guard(_repository.undoCare(undo));
    };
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
