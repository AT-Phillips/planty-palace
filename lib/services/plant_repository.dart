import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/care_log_entry.dart';
import '../models/garden.dart';
import '../models/journal_entry.dart';
import '../models/plant.dart';
import '../models/plant_photo.dart';
import '../utils/care_kind.dart';
import 'auth_service.dart';
import 'photo_storage_service.dart';

/// What it takes to put one care record back as it was.
typedef CareUndo =
    ({
      String plantId,
      CareKind kind,
      String logId,
      String? previous,
      String? snoozedUntil,
      Map<String, List<int>> gaps,
    });

/// One thing done, and what to put back if it is undone. Entries written by
/// older versions don't say, so those have no [undo].
typedef DoneTask =
    ({String logId, String plantId, CareKind kind, CareUndo? undo});

/// Firestore-backed replacement for the old local-SQLite DatabaseHelper.
/// Every document lives under the current user's UID, so data is scoped per
/// account and syncs across devices/reinstalls via the same Firebase Auth
/// account. Firestore's client SDK has built-in offline caching, so this is
/// the single source of truth - there's no separate local database anymore.
class PlantRepository {
  static const defaultGardenName = 'My Plants';

  PlantRepository.raw();

  /// Test seam. Screens construct their repository directly as
  /// `PlantRepository()`, which makes them impossible to render in a widget
  /// test without a live Firestore. Routing that call through a replaceable
  /// factory lets a test install a fake for the whole app in one line,
  /// without threading a repository parameter through every screen.
  ///
  /// Production code never sets this, so the default path is unchanged.
  static PlantRepository Function()? testFactory;

  factory PlantRepository() => testFactory?.call() ?? PlantRepository.raw();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  String get _uid {
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError(
        'No signed-in user - ensureSignedIn() must run before any data access.',
      );
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _gardens => FirebaseFirestore
      .instance
      .collection('users')
      .doc(_uid)
      .collection('gardens');

  CollectionReference<Map<String, dynamic>> get _plants => FirebaseFirestore
      .instance
      .collection('users')
      .doc(_uid)
      .collection('plants');

  CollectionReference<Map<String, dynamic>> get _careLog => FirebaseFirestore
      .instance
      .collection('users')
      .doc(_uid)
      .collection('care_log');

  CollectionReference<Map<String, dynamic>> _photos(String plantId) =>
      _plants.doc(plantId).collection('photos');

  CollectionReference<Map<String, dynamic>> _journal(String plantId) =>
      _plants.doc(plantId).collection('journal');

  /// Waits for the server to confirm [write], but not for long. With no
  /// signal Firestore keeps the write on the phone and sends it later, while
  /// its future never completes - which would leave a save spinning forever.
  static Future<void> _settled(Future<void> write) =>
      write.timeout(const Duration(seconds: 4), onTimeout: () {});

  // --- Gardens ---

  Future<String> insertGarden(Garden garden) async {
    final doc = _gardens.doc();
    await _settled(doc.set(garden.toMap()));
    return doc.id;
  }

  Future<List<Garden>> getGardens() async {
    final snapshot = await _gardens.orderBy(FieldPath.documentId).get();
    return snapshot.docs
        .map((d) => Garden.fromMap(d.data(), id: d.id))
        .toList();
  }

  Future<void> updateGarden(Garden garden) async {
    await _settled(_gardens.doc(garden.id).update(garden.toMap()));
  }

  /// Deletes a Space, moving its plants to [moveTo] in the same commit so an
  /// interruption can't leave them half moved.
  Future<void> deleteGarden(String id, {required String moveTo}) async {
    final plants = await _plants.where('gardenId', isEqualTo: id).get();
    final batch = _db.batch();
    for (final doc in plants.docs) {
      batch.update(doc.reference, {'gardenId': moveTo});
    }
    batch.delete(_gardens.doc(id));
    await _settled(batch.commit());
  }

  /// Hard-deletes every garden doc, including the default one - only for
  /// full account deletion, where there's no data left to reassign into.
  Future<void> deleteAllGardens() async {
    final snapshot = await _gardens.get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  /// The Space a plant goes in when none was chosen. If the original default
  /// has been renamed, that is the first Space there is, not a new one.
  Future<String> getOrCreateDefaultGardenId() async {
    final gardens = await getGardens();
    for (final g in gardens) {
      if (g.name == defaultGardenName) return g.id!;
    }
    if (gardens.isNotEmpty) return gardens.first.id!;
    return insertGarden(Garden(name: defaultGardenName));
  }

  /// Every plant plus the Spaces they live in.
  ///
  /// With [saved], only what this phone already has, which is immediate.
  /// Otherwise Firestore asks the server first, and without a signal takes
  /// some ten seconds to give up and use the same copy.
  Future<({List<Garden> spaces, List<Plant> plants})> getHubSnapshot({
    bool saved = false,
  }) async {
    final from = GetOptions(
      source: saved ? Source.cache : Source.serverAndCache,
    );
    final results = await Future.wait([_gardens.get(from), _plants.get(from)]);

    final spaces =
        results[0].docs.map((d) => Garden.fromMap(d.data(), id: d.id)).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final plants =
        results[1].docs.map((d) => Plant.fromMap(d.data(), id: d.id)).toList();

    return (spaces: spaces, plants: plants);
  }

  /// Care recorded since [since], newest first.
  Future<List<DoneTask>> getCareSince(
    DateTime since, {
    bool saved = false,
  }) async {
    final snapshot = await _careLog
        .where('wateredAt', isGreaterThanOrEqualTo: since.toIso8601String())
        .orderBy('wateredAt', descending: true)
        .get(GetOptions(source: saved ? Source.cache : Source.serverAndCache));
    return [for (final d in snapshot.docs) _doneTask(d.id, d.data())];
  }

  // --- Plants ---

  Future<List<Plant>> getPlants() async {
    final snapshot = await _plants.get();
    return snapshot.docs.map((d) => Plant.fromMap(d.data(), id: d.id)).toList();
  }

  Future<String> insertPlant(Plant plant) async {
    final doc = _plants.doc();
    await _settled(doc.set(plant.toMap()));
    return doc.id;
  }

  Future<void> updatePlant(Plant plant) async {
    await _settled(_plants.doc(plant.id).update(plant.toMap()));
  }

  static DoneTask _doneTask(String id, Map<String, dynamic> data) {
    final plantId = data['plantId'] as String;
    final kind = CareKindInfo.fromLogType(
      data['type'] as String? ?? 'watering',
    );
    final before = data['before'];
    return (
      logId: id,
      plantId: plantId,
      kind: kind,
      undo:
          before is Map
              ? (
                plantId: plantId,
                kind: kind,
                logId: id,
                previous: before['last'] as String?,
                snoozedUntil: before['snoozedUntil'] as String?,
                gaps: {
                  if (before['gaps'] case final List gaps)
                    kind.name: [for (final g in gaps) (g as num).toInt()],
                },
              )
              : null,
    );
  }

  /// Records care as done at [at]: the plant's "last done" stamp and a history
  /// entry, together. The entry also keeps what it replaced, so it can still
  /// be undone after the app has been closed. The entry ids come back at once, before the write lands,
  /// so an undo is possible even offline.
  ({List<String> logIds, Future<void> done}) recordCare(
    List<({Plant plant, CareKind kind, List<int>? gaps})> items,
    DateTime at,
  ) {
    final stamp = at.toIso8601String();
    final logs = [for (final _ in items) _careLog.doc()];
    final commits = <Future<void>>[];
    // Firestore allows 500 writes per batch, and each item is two.
    for (var start = 0; start < items.length; start += 200) {
      final batch = _db.batch();
      for (var i = start; i < items.length && i < start + 200; i++) {
        final (:plant, :kind, :gaps) = items[i];
        batch.update(_plants.doc(plant.id), {
          kind.lastPerformedField: stamp,
          'snoozes.${kind.name}': FieldValue.delete(),
          if (gaps != null) 'gaps.${kind.name}': gaps,
        });
        batch.set(logs[i], {
          'plantId': plant.id,
          'wateredAt': stamp,
          'type': kind.logType,
          'before': {
            'last': kind.lastPerformed(plant),
            'snoozedUntil': plant.snoozes[kind.name],
            'gaps': plant.gaps[kind.name],
          },
        });
      }
      commits.add(batch.commit());
    }
    return (
      logIds: [for (final log in logs) log.id],
      done: Future.wait(commits),
    );
  }

  Future<void> undoCare(List<CareUndo> items) async {
    for (var start = 0; start < items.length; start += 200) {
      final batch = _db.batch();
      for (final u in items.skip(start).take(200)) {
        batch.update(_plants.doc(u.plantId), {
          u.kind.lastPerformedField: u.previous,
          'gaps.${u.kind.name}': u.gaps[u.kind.name] ?? FieldValue.delete(),
          if (u.snoozedUntil != null) 'snoozes.${u.kind.name}': u.snoozedUntil,
        });
        batch.delete(_careLog.doc(u.logId));
      }
      await batch.commit();
    }
  }

  Future<void> setInterval(String plantId, CareKind kind, int days) =>
      _plants.doc(plantId).update({
        kind.intervalField: days,
        'gaps.${kind.name}': FieldValue.delete(),
      });

  /// Forgets how often [kind] has been done, so it starts learning again.
  Future<void> clearGaps(String plantId, CareKind kind) =>
      _plants.doc(plantId).update({'gaps.${kind.name}': FieldValue.delete()});

  Future<void> setSnoozes(String plantId, Map<String, String> snoozes) =>
      _plants.doc(plantId).update({'snoozes': snoozes});

  /// Deletes a plant and everything hanging off it.
  ///
  /// The three subcollection reads run concurrently, and the deletes are
  /// committed in as few [WriteBatch]es as possible. Previously each document was
  /// deleted in its own sequential round trip, which was slow for a plant
  /// with any history and - worse - left orphaned care logs, photos, and
  /// journal entries behind if the app was killed partway through.
  Future<void> deletePlant(String id) async {
    final results = await Future.wait([
      _careLog.where('plantId', isEqualTo: id).get(),
      _photos(id).get(),
      _journal(id).get(),
    ]);

    // Firestore allows 500 writes per batch, which years of watering can pass.
    // The plant itself goes last, so an interrupted delete can be repeated.
    final docs = [
      for (final snapshot in results)
        for (final doc in snapshot.docs) doc.reference,
      _plants.doc(id),
    ];
    for (var start = 0; start < docs.length; start += 400) {
      final batch = _db.batch();
      docs.skip(start).take(400).forEach(batch.delete);
      await _settled(batch.commit());
    }

    // Storage objects live outside Firestore, so they can't join the batch.
    // Done after the commit: a leftover image file is harmless, whereas a
    // Firestore row pointing at a deleted file would render broken.
    unawaited(PhotoStorageService().deleteAllPhotosForPlant(id));
  }

  // --- Growth photo timeline ---

  Future<List<PlantPhoto>> getPhotos(String plantId) async {
    final snapshot =
        await _photos(plantId).orderBy('takenAt', descending: true).get();
    return snapshot.docs
        .map((d) => PlantPhoto.fromMap(d.data(), id: d.id))
        .toList();
  }

  /// Uploads a new dated photo, adds it to the timeline, and makes it the
  /// plant's cover photo (shown in list views) since it's the newest.
  Future<PlantPhoto> addPhoto(String plantId, File file) async {
    final doc = _photos(plantId).doc();
    final takenAt = DateTime.now().toIso8601String();
    final photoUrl = await PhotoStorageService().uploadTimelinePhoto(
      plantId,
      doc.id,
      file,
    );
    await doc.set({'photoUrl': photoUrl, 'takenAt': takenAt});
    await _plants.doc(plantId).update({
      'photoUrl': photoUrl,
      'imagePath': file.path,
    });
    return PlantPhoto(id: doc.id, photoUrl: photoUrl, takenAt: takenAt);
  }

  /// Deletes one timeline photo. If it was the current cover, the next most
  /// recent remaining photo becomes the new cover (or the cover is cleared
  /// if none remain).
  Future<void> deletePhoto(String plantId, PlantPhoto photo) async {
    await PhotoStorageService().deleteTimelinePhoto(plantId, photo.id);
    await _photos(plantId).doc(photo.id).delete();

    final plantDoc = await _plants.doc(plantId).get();
    final currentCoverUrl = plantDoc.data()?['photoUrl'] as String?;
    if (currentCoverUrl != photo.photoUrl) return;

    final remaining = await getPhotos(plantId);
    if (remaining.isEmpty) {
      await _plants.doc(plantId).update({'photoUrl': null, 'imagePath': ''});
    } else {
      await _plants.doc(plantId).update({
        'photoUrl': remaining.first.photoUrl,
        'imagePath': '',
      });
    }
  }

  /// Sets an existing timeline photo as the cover without changing the
  /// timeline itself.
  Future<void> setCoverPhoto(String plantId, PlantPhoto photo) async {
    await _plants.doc(plantId).update({
      'photoUrl': photo.photoUrl,
      'imagePath': '',
    });
  }

  // --- Care log ---

  /// [wateredAt] is a historical field name kept for backward compatibility
  /// with existing entries - it holds the timestamp for any care event type
  /// (watering or fertilizing), not just watering.
  Future<void> logCareEvent(
    String plantId,
    String wateredAt, {
    String type = 'watering',
  }) async {
    await _settled(
      _careLog.doc().set({
        'plantId': plantId,
        'wateredAt': wateredAt,
        'type': type,
      }),
    );
  }

  /// Returns watering and fertilizing events for a plant, most recent first.
  /// Entries logged before fertilizing tracking existed have no `type`
  /// field and are treated as watering events.
  Future<List<CareLogEntry>> getCareHistory(String plantId) async {
    // An equality filter plus an order-by on a different field needs a
    // composite index (see firestore.indexes.json). If that index is missing
    // or still building, Firestore fails the query outright with
    // `failed-precondition` - which previously took the whole plant detail
    // screen's load down with it. Fall back to fetching the plant's entries
    // unordered and sorting them here: the same result, slightly more data
    // over the wire, and the screen keeps working while an index builds.
    QuerySnapshot<Map<String, dynamic>> snapshot;
    var sortLocally = false;
    try {
      snapshot =
          await _careLog
              .where('plantId', isEqualTo: plantId)
              .orderBy('wateredAt', descending: true)
              .get();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      snapshot = await _careLog.where('plantId', isEqualTo: plantId).get();
      sortLocally = true;
    }

    final entries =
        snapshot.docs.map((d) {
          final data = d.data();
          return CareLogEntry(
            type: data['type'] as String? ?? 'watering',
            timestamp: data['wateredAt'] as String,
          );
        }).toList();

    // Timestamps are ISO-8601, so lexicographic order is chronological.
    if (sortLocally) {
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    return entries;
  }

  // --- Journal notes ---

  Future<List<JournalEntry>> getJournalEntries(String plantId) async {
    final snapshot =
        await _journal(plantId).orderBy('createdAt', descending: true).get();
    return snapshot.docs
        .map((d) => JournalEntry.fromMap(d.data(), id: d.id))
        .toList();
  }

  Future<JournalEntry> addJournalEntry(String plantId, String text) async {
    final createdAt = DateTime.now().toIso8601String();
    final doc = _journal(plantId).doc();
    await _settled(doc.set({'text': text, 'createdAt': createdAt}));
    return JournalEntry(id: doc.id, text: text, createdAt: createdAt);
  }

  Future<void> deleteJournalEntry(String plantId, String entryId) async {
    await _settled(_journal(plantId).doc(entryId).delete());
  }
}
