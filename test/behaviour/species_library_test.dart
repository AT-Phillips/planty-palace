import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planty_palace/widgets/pet_warning.dart';
import 'package:planty_palace/services/perenual_service.dart';
import 'package:planty_palace/services/species_library.dart';

/// Runs against the real bundled data, so a bad rebuild fails here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final library = SpeciesLibrary.parse(
    File('assets/data/species.json').readAsStringSync(),
  );
  String? top(String q) {
    final results = library.search(q);
    return results.isEmpty ? null : results.first.scientificName;
  }

  test('finds plants by the names people type', () {
    expect(top('monstera'), 'Monstera deliciosa');
    expect(top('pothos'), 'Epipremnum aureum');
    expect(top('snake plant'), 'Dracaena trifasciata');
    expect(top("mother-in-law's tongue"), 'Dracaena trifasciata');
    expect(top('Sansevieria trifasciata'), 'Dracaena trifasciata');
    expect(top('zz'), 'Zamioculcas zamiifolia');
    expect(top('japanese map'), 'Acer palmatum');
  });

  test('common kinds of plant can be searched for', () {
    for (final c in ['Succulent', 'Fern', 'Cactus', 'Orchid', 'Palm', 'Ivy']) {
      expect(library.search(c).length, greaterThan(5), reason: c);
    }
    expect(library.search('succulents'), isNotEmpty);
  });

  test('unknown plants are left to the network, not guessed', () {
    expect(library.search('silver maple'), isEmpty);
    expect(library.lookup('Monstera obliqua'), isNull);
    expect(library.lookup(''), isNull);
  });

  test('a cultivar resolves to its species', () {
    expect(
      library.lookup("Monstera deliciosa 'Thai Constellation'")?.scientificName,
      'Monstera deliciosa',
    );
  });

  test('pet toxicity matches ASPCA, and unknown stays unknown', () {
    bool? pets(String n) => library.lookup(n)!.poisonousToPets;
    for (final n in [
      'Epipremnum aureum', 'Dieffenbachia seguine', 'Lilium longiflorum',
      'Cycas revoluta', 'Aloe vera', 'Nerium oleander',
      'Zamioculcas zamiifolia', 'Anthurium andraeanum', //
    ]) {
      expect(pets(n), isTrue, reason: n);
    }
    expect(pets('Chlorophytum comosum'), isFalse);
    expect(pets('Nephrolepis exaltata'), isFalse);
    expect(pets('Persea americana'), isNull);
  });

  test('the service answers from the library without Firebase', () async {
    // Firebase is not initialized here, so any network path would throw.
    final service = PerenualService();
    final results = await service.searchSpecies('fiddle leaf');
    final detail = await service.fetchSpeciesDetail(results.first.id);
    expect(detail?.scientificName, 'Ficus lyrata');
    expect(detail?.family, 'Moraceae');
    final care = await service.lookup('Dracaena trifasciata');
    expect(care?.wateringIntervalDays, 16);
  });

  test('every list on Explore has plants in it, and only the right ones', () {
    expect(library.browse().length, greaterThan(400));
    for (final list in [
      library.browse(petSafe: true),
      library.browse(easy: true),
      library.browse(lowLight: true),
    ]) {
      expect(list.length, greaterThan(10));
      expect(list.length, lessThan(library.browse().length));
    }
    for (final plant in library.browse(petSafe: true)) {
      expect(
        library.lookup(plant.scientificName)?.poisonousToPets,
        isFalse,
        reason: plant.scientificName,
      );
    }
  });

  test('lilies that can kill a cat are called out, and lookalikes are not', () {
    for (final deadly in [
      'Lilium longiflorum',
      'Lilium candidum',
      'Hemerocallis fulva',
    ]) {
      expect(isDeadlyToCats(deadly), isTrue, reason: deadly);
    }
    // Peace lily, calla lily: a sore mouth, not kidney failure.
    for (final other in ['Spathiphyllum wallisii', 'Zantedeschia aethiopica']) {
      expect(isDeadlyToCats(other), isFalse, reason: other);
    }
  });
}
