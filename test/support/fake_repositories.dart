import 'dart:io';

import 'package:planty_palace/models/care_log_entry.dart';
import 'package:planty_palace/models/garden.dart';
import 'package:planty_palace/models/journal_entry.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/models/plant_photo.dart';
import 'package:planty_palace/models/propagation.dart';
import 'package:planty_palace/models/wishlist_item.dart';
import 'package:planty_palace/services/plant_repository.dart';
import 'package:planty_palace/services/plant_store.dart';
import 'package:planty_palace/services/propagation_repository.dart';
import 'package:planty_palace/services/wishlist_repository.dart';
import 'package:planty_palace/utils/care_kind.dart';

/// In-memory stand-ins for the Firestore-backed repositories, installed via
/// the `testFactory` seams so whole screens can be rendered and driven in a
/// widget test without a live backend.
///
/// Only the methods the screens actually call are overridden; anything else
/// would still hit Firestore, which surfaces immediately as a test failure
/// rather than silently passing.

/// A timestamp [days] in the past, as the ISO-8601 string the models store.
String daysAgo(int days) =>
    DateTime.now().subtract(Duration(days: days)).toIso8601String();

/// A fixed sample collection covering every care state the UI renders:
/// badly overdue, due today, comfortably scheduled, and unscheduled.
List<Plant> samplePlants() => [
  Plant(
    id: 'p1',
    name: 'Fiddle Leaf Fig',
    species: 'Ficus lyrata',
    imagePath: '',
    careInstructions: '',
    gardenId: 'g1',
    lastWatered: daysAgo(12),
    wateringIntervalDays: 7,
    lastFertilized: daysAgo(40),
    fertilizingIntervalDays: 30,
  ),
  Plant(
    id: 'p2',
    name: 'Monstera',
    species: 'Monstera deliciosa',
    imagePath: '',
    careInstructions: '',
    gardenId: 'g1',
    lastWatered: daysAgo(7),
    wateringIntervalDays: 7,
  ),
  Plant(
    id: 'p3',
    name: 'Snake Plant',
    species: 'Dracaena trifasciata',
    imagePath: '',
    careInstructions: '',
    gardenId: 'g2',
    lastWatered: daysAgo(2),
    wateringIntervalDays: 21,
  ),
  Plant(
    id: 'p4',
    name: 'Pilea',
    species: 'Pilea peperomioides',
    imagePath: '',
    careInstructions: '',
    gardenId: 'g2',
    lastWatered: daysAgo(9),
    wateringIntervalDays: 8,
  ),
  Plant(
    id: 'p5',
    name: 'ZZ Plant',
    species: 'Zamioculcas zamiifolia',
    imagePath: '',
    careInstructions: '',
    gardenId: 'g1',
  ),
];

/// The same collection with every schedule freshly satisfied, so nothing is
/// due or overdue - the hub's "all caught up" state.
List<Plant> caughtUpPlants() => [
  for (final plant in samplePlants())
    plant.copyWith(
      lastWatered: daysAgo(0),
      lastFertilized: daysAgo(0),
      lastRepotted: daysAgo(0),
      lastPruned: daysAgo(0),
    ),
];

List<Garden> sampleGardens() => [
  Garden(id: 'g1', name: 'Living Room'),
  Garden(id: 'g2', name: 'Bedroom'),
];

class FakePlantRepository extends PlantRepository {
  /// Set to hold the server's answer back, as a poor signal would.
  Future<void>? slowServer;

  FakePlantRepository({List<Plant>? plants, List<Garden>? gardens})
    : plants = plants ?? samplePlants(),
      gardens = gardens ?? sampleGardens(),
      super.raw();

  /// Makes every read throw, to exercise the error states.
  FakePlantRepository.failing()
    : plants = [],
      gardens = [],
      shouldFail = true,
      super.raw();

  List<Plant> plants;
  List<Garden> gardens;
  bool shouldFail = false;

  /// Records what the UI asked the repository to do, so a test can assert on
  /// behaviour rather than only on pixels.
  final List<String> calls = [];

  void _guard() {
    if (shouldFail) throw StateError('offline');
  }

  @override
  Future<List<Plant>> getPlants() async {
    _guard();
    return List.of(plants);
  }

  @override
  Future<List<Garden>> getGardens() async {
    _guard();
    return List.of(gardens);
  }

  @override
  Future<({List<Garden> spaces, List<Plant> plants})> getHubSnapshot({
    bool saved = false,
  }) async {
    if (!saved && slowServer != null) await slowServer;
    _guard();
    return (spaces: List.of(gardens), plants: List.of(plants));
  }

  @override
  Future<List<DoneTask>> getCareSince(
    DateTime since, {
    bool saved = false,
  }) async {
    _guard();
    return List.of(log);
  }

  /// Care recorded today, newest first.
  List<DoneTask> log = [];
  int _nextLog = 0;

  /// Makes writes fail while reads carry on working.
  bool failWrites = false;

  Plant plant(String id) => plants.firstWhere((p) => p.id == id);

  void _set(Plant updated) =>
      plants = [for (final p in plants) p.id == updated.id ? updated : p];

  @override
  ({List<String> logIds, Future<void> done}) recordCare(
    List<({Plant plant, CareKind kind, List<int>? gaps})> items,
    DateTime at,
  ) {
    final ids = [for (final _ in items) 'log${_nextLog++}'];
    calls.add(
      'recordCare:'
      '${items.map((i) => '${i.plant.id}/${i.kind.name}').join(',')}',
    );
    if (failWrites) {
      return (
        logIds: ids,
        done: Future<void>.delayed(
          const Duration(milliseconds: 1),
          () => throw StateError('offline'),
        ),
      );
    }
    for (var i = 0; i < items.length; i++) {
      final map =
          items[i].kind.withPerformed(plant(items[i].plant.id!), at).toMap();
      if (items[i].gaps case final gaps?) {
        map['gaps'] = {
          ...plant(items[i].plant.id!).gaps,
          items[i].kind.name: gaps,
        };
      }
      _set(Plant.fromMap(map, id: items[i].plant.id));
      log.insert(0, (
        logId: ids[i],
        plantId: items[i].plant.id!,
        kind: items[i].kind,
        undo: (
          plantId: items[i].plant.id!,
          kind: items[i].kind,
          logId: ids[i],
          previous: items[i].kind.lastPerformed(items[i].plant),
          snoozedUntil: items[i].plant.snoozes[items[i].kind.name],
          gaps: items[i].plant.gaps,
        ),
      ));
    }
    return (logIds: ids, done: Future.value());
  }

  @override
  Future<void> undoCare(List<CareUndo> items) async {
    calls.add('undoCare:${items.length}');
    for (final u in items) {
      final map = plant(u.plantId).toMap();
      map[u.kind.lastPerformedField] = u.previous;
      map['gaps'] = u.gaps;
      _set(Plant.fromMap(map, id: u.plantId));
      log.removeWhere((l) => l.logId == u.logId);
    }
  }

  @override
  Future<void> setInterval(String plantId, CareKind kind, int days) async {
    calls.add('setInterval:$plantId/${kind.name}:$days');
    final map = plant(plantId).toMap()..[kind.intervalField] = days;
    map['gaps'] = {...plant(plantId).gaps}..remove(kind.name);
    _set(Plant.fromMap(map, id: plantId));
  }

  @override
  Future<void> clearGaps(String plantId, CareKind kind) async {
    calls.add('clearGaps:$plantId/${kind.name}');
    final map = plant(plantId).toMap();
    map['gaps'] = {...plant(plantId).gaps}..remove(kind.name);
    _set(Plant.fromMap(map, id: plantId));
  }

  @override
  Future<void> setSnoozes(String plantId, Map<String, String> snoozes) async {
    calls.add('setSnoozes:$plantId:${snoozes.keys.join(',')}');
    _set(plant(plantId).copyWith(snoozes: snoozes));
  }

  @override
  Future<String> insertPlant(Plant plant) async {
    final id = 'new${plants.length}';
    calls.add('insertPlant:${plant.name}:${plant.gardenId}');
    plants = [...plants, plant.copyWith(id: id)];
    return id;
  }

  @override
  Future<void> updatePlant(Plant plant) async {
    calls.add('updatePlant:${plant.id}');
    _set(plant);
  }

  @override
  Future<void> logCareEvent(
    String plantId,
    String wateredAt, {
    String type = 'watering',
  }) async {
    calls.add('logCareEvent:$plantId:$type');
  }

  @override
  Future<void> deletePlant(String id) async {
    calls.add('deletePlant:$id');
    plants.removeWhere((p) => p.id == id);
  }

  @override
  Future<String> insertGarden(Garden garden) async {
    calls.add('insertGarden:${garden.name}');
    final id = 'g${gardens.length + 1}';
    gardens.add(Garden(id: id, name: garden.name));
    return id;
  }

  @override
  Future<void> updateGarden(Garden garden) async {
    calls.add('updateGarden:${garden.id}:${garden.name}');
    final index = gardens.indexWhere((g) => g.id == garden.id);
    if (index != -1) gardens[index] = garden;
  }

  @override
  Future<void> deleteGarden(String id, {required String moveTo}) async {
    calls.add('deleteGarden:$id>$moveTo');
    gardens.removeWhere((g) => g.id == id);
  }

  @override
  Future<List<PlantPhoto>> getPhotos(String plantId) async => [];

  @override
  Future<List<CareLogEntry>> getCareHistory(String plantId) async => [
    CareLogEntry(type: 'watering', timestamp: daysAgo(2)),
    CareLogEntry(type: 'fertilizing', timestamp: daysAgo(11)),
    CareLogEntry(type: 'watering', timestamp: daysAgo(14)),
  ];

  @override
  Future<List<JournalEntry>> getJournalEntries(String plantId) async => [
    JournalEntry(
      id: 'j1',
      text:
          'New leaf unfurling on the north side. Moved it a foot closer '
          'to the window.',
      createdAt: daysAgo(4),
    ),
  ];

  @override
  Future<JournalEntry> addJournalEntry(String plantId, String text) async {
    calls.add('addJournalEntry:$plantId');
    return JournalEntry(
      id: 'j${DateTime.now().microsecondsSinceEpoch}',
      text: text,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  @override
  Future<void> deleteJournalEntry(String plantId, String entryId) async {
    calls.add('deleteJournalEntry:$entryId');
  }
}

class FakePropagationRepository extends PropagationRepository {
  FakePropagationRepository(this.cuttings) : super.raw();

  List<Propagation> cuttings;

  static List<Propagation> sample() => [
    Propagation(
      id: 'c1',
      name: 'Pothos cutting',
      method: 'Water',
      startedAt: daysAgo(12),
      notes: 'Two nodes under water, on the kitchen sill.',
      parentSpeciesSnapshot: 'Epipremnum aureum',
    ),
    Propagation(
      id: 'c2',
      name: 'Monstera node',
      method: 'Soil',
      startedAt: daysAgo(70),
      parentPlantId: 'p2',
      isPromoted: true,
      promotedPlantId: 'p2',
    ),
  ];

  @override
  Future<List<Propagation>> getPropagations() async => List.of(cuttings);

  @override
  Future<List<PlantPhoto>> getPhotos(String propagationId) async => [];

  @override
  Future<String> insertPropagation(Propagation propagation) async {
    final id = 'c${cuttings.length + 1}';
    cuttings = [propagation.copyWith(id: id), ...cuttings];
    return id;
  }

  @override
  Future<void> updatePropagation(Propagation propagation) async {
    cuttings = [
      for (final c in cuttings) c.id == propagation.id ? propagation : c,
    ];
  }

  @override
  Future<void> markPromoted(String id, String plantId) async {
    cuttings = [
      for (final c in cuttings)
        c.id == id ? c.copyWith(isPromoted: true, promotedPlantId: plantId) : c,
    ];
  }
}

class FakeWishlistRepository extends WishlistRepository {
  FakeWishlistRepository({List<WishlistItem>? items})
    : items = items ?? sampleWishlist(),
      super.raw();

  final List<WishlistItem> items;

  static List<WishlistItem> sampleWishlist() => [
    WishlistItem(
      id: 'monstera_adansonii',
      scientificName: 'Monstera adansonii',
      commonName: 'Swiss Cheese Vine',
      savedAt: daysAgo(3),
    ),
    WishlistItem(
      id: 'calathea_orbifolia',
      scientificName: 'Calathea orbifolia',
      commonName: 'Prayer Plant',
      savedAt: daysAgo(9),
    ),
  ];

  @override
  Future<List<WishlistItem>> getWishlist() async => List.of(items);

  @override
  Future<bool> isSaved(String scientificName) async =>
      items.any((i) => i.scientificName == scientificName);
}

/// Installs the fakes for the duration of a test. Returns the plant fake so
/// the test can inspect [FakePlantRepository.calls] or mutate its data.
FakePlantRepository installFakeRepositories({
  FakePlantRepository? plantRepository,
  List<Propagation>? cuttings,
  List<WishlistItem>? wishlist,
}) {
  final plants = plantRepository ?? FakePlantRepository();
  PlantRepository.testFactory = () => plants;
  final propagations = FakePropagationRepository(
    cuttings ?? FakePropagationRepository.sample(),
  );
  PropagationRepository.testFactory = () => propagations;
  WishlistRepository.testFactory =
      () => FakeWishlistRepository(items: wishlist);
  PlantStore.instance.reset();
  return plants;
}

void clearFakeRepositories() {
  PlantRepository.testFactory = null;
  PropagationRepository.testFactory = null;
  WishlistRepository.testFactory = null;
}

/// Guards against a stray real file read in a widget test.
bool photoFileExists(String path) => path.isNotEmpty && File(path).existsSync();
