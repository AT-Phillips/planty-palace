import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'species_library.dart';

class PerenualSpeciesSummary {
  /// For a species known only by name, such as an old wishlist entry.
  static const unknownId = 0;

  final int id;
  final String scientificName;
  final String? commonName;
  final String? thumbnailUrl;

  PerenualSpeciesSummary({
    required this.id,
    required this.scientificName,
    this.commonName,
    this.thumbnailUrl,
  });

  factory PerenualSpeciesSummary.fromMap(Map<String, dynamic> map) {
    return PerenualSpeciesSummary(
      id: map['id'] as int,
      scientificName: map['scientificName'] as String,
      commonName: map['commonName'] as String?,
      thumbnailUrl: map['thumbnailUrl'] as String?,
    );
  }
}

/// Care advice and reference facts for a species. Every field the source
/// didn't provide is null - never fabricated content presented as fact.
class PerenualSpeciesDetail {
  final String scientificName;
  final String? commonName;
  final String? imageUrl;
  final int? wateringIntervalDays;
  final String careInstructions;
  final String? description;
  final String? origin;
  final String? family;
  final bool? poisonousToHumans;
  final bool? poisonousToPets;

  PerenualSpeciesDetail({
    required this.scientificName,
    this.commonName,
    this.imageUrl,
    required this.wateringIntervalDays,
    required this.careInstructions,
    this.description,
    this.origin,
    this.family,
    this.poisonousToHumans,
    this.poisonousToPets,
  });

  factory PerenualSpeciesDetail.fromMap(Map<String, dynamic> map) {
    return PerenualSpeciesDetail(
      scientificName: map['scientificName'] as String,
      commonName: map['commonName'] as String?,
      imageUrl: map['imageUrl'] as String?,
      wateringIntervalDays: map['wateringIntervalDays'] as int?,
      careInstructions: map['careInstructions'] as String? ?? '',
      description: map['description'] as String?,
      origin: map['origin'] as String?,
      family: map['family'] as String?,
      poisonousToHumans: map['poisonousToHumans'] as bool?,
      poisonousToPets: map['poisonousToPets'] as bool?,
    );
  }
}

/// Looks up plant-care data and reference facts: first in the bundled
/// [SpeciesLibrary], then, for plants it doesn't cover, in the Perenual species
/// database - via Cloud Functions (`searchSpecies`/`fetchSpeciesDetail`),
/// which hold the real API key server-side and serve a shared Firestore
/// cache, rather than calling Perenual directly with a key embedded in the
/// client. See functions/src/perenual.ts.
class PerenualService {
  // Resolved lazily rather than at construction so simply creating the
  // service (e.g. when its screen mounts) never touches Firebase before
  // it's initialized.
  HttpsCallable _callable(String name) =>
      FirebaseFunctions.instance.httpsCallable(
        name,
        // The default is a minute, which is a long time to look at a spinner.
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );

  /// Everything known about the plant called [name], or null. Purely additive
  /// enrichment, so a failure is treated as no data, never an error.
  Future<PerenualSpeciesDetail?> lookup(String name) async {
    try {
      final local = (await SpeciesLibrary.load()).lookup(name);
      if (local != null) return local;
      for (final match in await _searchPerenual(name)) {
        // Only the plant that was asked for. The closest text match to a
        // made-up name is some other plant, with the wrong care advice.
        if (_sameSpecies(match, name)) return fetchSpeciesDetail(match.id);
      }
    } catch (e) {
      debugPrint('Species lookup failed: $e');
    }
    return null;
  }

  static bool _sameSpecies(PerenualSpeciesSummary match, String name) {
    String two(String s) => s.toLowerCase().split(' ').take(2).join(' ');
    return two(match.scientificName) == two(name) ||
        match.commonName?.toLowerCase() == name.toLowerCase();
  }

  /// Species matching [query], best first.
  ///
  /// Unlike [lookup] this throws on failure, so a search that couldn't run is
  /// never shown as "no matches".
  Future<List<PerenualSpeciesSummary>> searchSpecies(String query) async {
    if (query.trim().isEmpty) return [];

    final local = (await SpeciesLibrary.load()).search(query);
    if (local.isNotEmpty) return local;
    return _searchPerenual(query);
  }

  Future<List<PerenualSpeciesSummary>> _searchPerenual(String query) async {
    await AuthService.instance.ensureSignedIn();
    final result = await _callable('searchSpecies').call({'query': query});
    return [
      for (final entry in result.data as List)
        PerenualSpeciesSummary.fromMap(Map<String, dynamic>.from(entry)),
    ];
  }

  Future<PerenualSpeciesDetail?> fetchSpeciesDetail(int id) async {
    if (SpeciesLibrary.ownsId(id)) {
      return (await SpeciesLibrary.load()).detail(id);
    }
    try {
      await AuthService.instance.ensureSignedIn();
      final result = await _callable('fetchSpeciesDetail').call({'id': id});
      return PerenualSpeciesDetail.fromMap(
        Map<String, dynamic>.from(result.data as Map),
      );
    } catch (_) {
      return null;
    }
  }
}
