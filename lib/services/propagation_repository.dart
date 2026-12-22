import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/plant_photo.dart';
import '../models/propagation.dart';
import 'auth_service.dart';
import 'photo_storage_service.dart';

/// Firestore-backed repository for Propagations - mirrors PlantRepository's
/// shape (kept as a separate parallel repository rather than a shared
/// generic base, matching this codebase's existing convention of small
/// parallel services).
class PropagationRepository {
  PropagationRepository.raw();

  /// Test seam - see [PlantRepository.testFactory].
  static PropagationRepository Function()? testFactory;

  factory PropagationRepository() =>
      testFactory?.call() ?? PropagationRepository.raw();

  String get _uid {
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) {
      throw StateError(
        'No signed-in user - ensureSignedIn() must run before any data access.',
      );
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _propagations =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('propagations');

  CollectionReference<Map<String, dynamic>> _photos(String propagationId) =>
      _propagations.doc(propagationId).collection('photos');

  /// See PlantRepository: offline writes are kept and sent later, and their
  /// futures don't complete until then.
  static Future<void> _settled(Future<void> write) =>
      write.timeout(const Duration(seconds: 4), onTimeout: () {});

  Future<String> insertPropagation(Propagation propagation) async {
    final doc = _propagations.doc();
    await _settled(doc.set(propagation.toMap()));
    return doc.id;
  }

  Future<List<Propagation>> getPropagations() async {
    final snapshot =
        await _propagations.orderBy('startedAt', descending: true).get();
    return snapshot.docs
        .map((d) => Propagation.fromMap(d.data(), id: d.id))
        .toList();
  }

  Future<void> updatePropagation(Propagation propagation) async {
    await _settled(
      _propagations.doc(propagation.id).update(propagation.toMap()),
    );
  }

  Future<void> deletePropagation(String id) async {
    final photos = await _photos(id).get();
    final batch = FirebaseFirestore.instance.batch();
    for (final photo in photos.docs) {
      batch.delete(photo.reference);
    }
    batch.delete(_propagations.doc(id));
    await _settled(batch.commit());
    unawaited(PhotoStorageService().deleteAllPhotosForPlant(id));
  }

  Future<void> markPromoted(
    String propagationId,
    String promotedPlantId,
  ) async {
    await _propagations.doc(propagationId).update({
      'isPromoted': true,
      'promotedPlantId': promotedPlantId,
    });
  }

  // --- Growth photo timeline (mirrors PlantRepository) ---

  Future<List<PlantPhoto>> getPhotos(String propagationId) async {
    final snapshot =
        await _photos(propagationId).orderBy('takenAt', descending: true).get();
    return snapshot.docs
        .map((d) => PlantPhoto.fromMap(d.data(), id: d.id))
        .toList();
  }

  Future<PlantPhoto> addPhoto(String propagationId, File file) async {
    final doc = _photos(propagationId).doc();
    final takenAt = DateTime.now().toIso8601String();
    final photoUrl = await PhotoStorageService().uploadTimelinePhoto(
      propagationId,
      doc.id,
      file,
    );
    await doc.set({'photoUrl': photoUrl, 'takenAt': takenAt});
    await _propagations.doc(propagationId).update({
      'photoUrl': photoUrl,
      'imagePath': file.path,
    });
    return PlantPhoto(id: doc.id, photoUrl: photoUrl, takenAt: takenAt);
  }

  Future<void> deletePhoto(String propagationId, PlantPhoto photo) async {
    await PhotoStorageService().deleteTimelinePhoto(propagationId, photo.id);
    await _photos(propagationId).doc(photo.id).delete();

    final doc = await _propagations.doc(propagationId).get();
    final currentCoverUrl = doc.data()?['photoUrl'] as String?;
    if (currentCoverUrl != photo.photoUrl) return;

    final remaining = await getPhotos(propagationId);
    if (remaining.isEmpty) {
      await _propagations.doc(propagationId).update({
        'photoUrl': null,
        'imagePath': '',
      });
    } else {
      await _propagations.doc(propagationId).update({
        'photoUrl': remaining.first.photoUrl,
        'imagePath': '',
      });
    }
  }

  Future<void> setCoverPhoto(String propagationId, PlantPhoto photo) async {
    await _propagations.doc(propagationId).update({
      'photoUrl': photo.photoUrl,
      'imagePath': '',
    });
  }
}
