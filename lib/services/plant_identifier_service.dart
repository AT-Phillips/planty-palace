import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'auth_service.dart';

/// One candidate match from an identification request, ranked by [score]
/// (PlantNet's own confidence, 0.0-1.0).
class PlantSuggestion {
  final String scientificName;
  final String? commonName;
  final double score;

  PlantSuggestion({
    required this.scientificName,
    required this.commonName,
    required this.score,
  });

  factory PlantSuggestion.fromMap(Map<String, dynamic> map) {
    return PlantSuggestion(
      scientificName: map['scientificName'] as String,
      commonName: map['commonName'] as String?,
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// The day's identifications are used up.
class IdentifyLimitReached implements Exception {}

/// Identifies a plant from a photo via the `identifyPlant` Cloud Function
/// (see functions/src/identify.ts), which holds the real PlantNet API key
/// server-side and enforces a per-user daily cap - rather than calling
/// PlantNet directly with a key embedded in the client.
class PlantIdentifierService {
  PlantIdentifierService.raw();

  /// Test seam - see [PlantRepository.testFactory].
  static PlantIdentifierService Function()? testFactory;

  factory PlantIdentifierService() =>
      testFactory?.call() ?? PlantIdentifierService.raw();

  Future<List<PlantSuggestion>> identify(File photo) async {
    await AuthService.instance.ensureSignedIn();
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign-in must complete before identifying a plant.');
    }

    final path =
        'identify_temp/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final upload = FirebaseStorage.instance.ref(path);
    await upload.putFile(photo).timeout(const Duration(seconds: 40));

    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('identifyPlant')
          // "auto" has PlantNet work out for itself whether it's looking at a
          // leaf, a flower, fruit or bark.
          .call({'imagePath': path, 'organ': 'auto'});
      return [
        for (final entry in result.data as List)
          PlantSuggestion.fromMap(Map<String, dynamic>.from(entry)),
      ];
    } on FirebaseFunctionsException catch (e) {
      // The function deletes the photo when it is done. If it never ran, this
      // does; if it did, there is nothing left to delete.
      unawaited(upload.delete().catchError((Object _) {}));
      if (e.code == 'resource-exhausted') throw IdentifyLimitReached();
      rethrow;
    }
  }
}
