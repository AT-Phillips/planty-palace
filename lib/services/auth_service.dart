import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'photo_storage_service.dart';
import 'plant_repository.dart';
import 'propagation_repository.dart';
import 'wishlist_repository.dart';

/// Turns a Firebase Auth failure into something worth showing a person.
///
/// Screens previously surfaced `e.toString()` directly, which renders as
/// `[firebase_auth/weak-password] Password should be at least 6 characters`
/// - a bracketed error code and an internal message in the middle of a
/// profile form. These are the codes this app can actually produce; anything
/// unrecognised falls back to a generic line rather than leaking internals.
String authErrorMessage(Object error) {
  final code = error is FirebaseAuthException ? error.code : '';
  return switch (code) {
    'invalid-email' => 'That email address does not look right.',
    'email-already-in-use' || 'credential-already-in-use' =>
      'That email is already linked to another account.',
    'weak-password' => 'Pick a password at least 6 characters long.',
    'wrong-password' ||
    'invalid-credential' => 'That email or password is not right. Try again.',
    'user-not-found' => 'No account exists for that email.',
    'user-mismatch' => 'Those credentials belong to a different account.',
    'requires-recent-login' =>
      'For security, sign in again before making this change.',
    'too-many-requests' =>
      'Too many attempts. Wait a few minutes and try again.',
    'network-request-failed' =>
      'No connection. Check your network and try again.',
    'operation-not-allowed' =>
      'That sign-in method is not enabled for this app.',
    _ => 'Something went wrong. Please try again.',
  };
}

/// Wraps Firebase Auth with an anonymous-first model: every install signs in
/// anonymously automatically (no signup friction), and can later "upgrade"
/// that same account to an email/password so its data is recoverable on
/// another device. Not available on platforms Firebase isn't configured for
/// (Windows/Linux desktop, used for local dev) — callers should check
/// [isAvailable] before relying on auth state.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool get isAvailable => Firebase.apps.isNotEmpty;

  User? get currentUser =>
      isAvailable ? FirebaseAuth.instance.currentUser : null;

  bool get isAnonymous => currentUser?.isAnonymous ?? true;

  String? get email => currentUser?.email;

  String? get displayName => currentUser?.displayName;

  String? get photoUrl => currentUser?.photoURL;

  /// Signs in anonymously if no user is currently signed in. Call once on
  /// app start. No-ops on platforms where Firebase isn't configured.
  Future<void> ensureSignedIn() async {
    if (!isAvailable || FirebaseAuth.instance.currentUser != null) return;
    // Startup and the first load both ask. Asking twice at once would make two
    // guests, and leave one's plants behind.
    await (_signingIn ??= FirebaseAuth.instance
        .signInAnonymously()
        .whenComplete(() => _signingIn = null));
  }

  Future<UserCredential>? _signingIn;

  /// Links the current anonymous account to an email/password credential,
  /// preserving the same user ID (and therefore, once data sync is wired up,
  /// the same data) rather than creating a separate account.
  Future<void> upgradeToEmailAccount(String email, String password) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('No signed-in user to upgrade.');
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.linkWithCredential(credential);
  }

  /// Signs into an existing email/password account, e.g. on a new device
  /// where a previous "Save my account" upgrade was done elsewhere.
  Future<void> signInExisting(String email, String password) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) =>
      FirebaseAuth.instance.sendPasswordResetEmail(email: email);

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    await ensureSignedIn();
  }

  /// Updates the current user's display name and/or photo. [photoUrl] may
  /// be a real Storage download URL, or a `preset:N` sentinel identifying a
  /// built-in icon avatar - Firebase Auth treats it as an opaque string
  /// either way, so no separate profile datastore is needed.
  Future<void> updateProfile({String? displayName, String? photoUrl}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('No signed-in user.');
    if (displayName != null) await user.updateDisplayName(displayName);
    if (photoUrl != null) await user.updatePhotoURL(photoUrl);
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      throw Exception('No email/password account to update.');
    }
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  /// Permanently deletes the current user's Spaces, plants, cuttings, care
  /// history, photos, wishlist and the auth account itself. [currentPassword]
  /// is required to reauthenticate email/password accounts (Firebase
  /// rejects deletion on a session that isn't "recently" signed in).
  Future<void> deleteAccount({String? currentPassword}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('No signed-in user.');

    if (!user.isAnonymous && user.email != null && currentPassword != null) {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
    }

    final plantRepository = PlantRepository();
    for (final plant in await plantRepository.getPlants()) {
      await plantRepository.deletePlant(plant.id!);
    }
    final propagationRepository = PropagationRepository();
    for (final propagation in await propagationRepository.getPropagations()) {
      await propagationRepository.deletePropagation(propagation.id!);
    }
    await plantRepository.deleteAllGardens();
    await WishlistRepository().deleteAll();
    await PhotoStorageService().deleteProfilePhoto(user.uid);

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      // Firebase won't delete a guest that first signed in a while ago, and a
      // guest has no password to confirm. Its data is gone, so let go of it.
      if (!user.isAnonymous || e.code != 'requires-recent-login') rethrow;
      await FirebaseAuth.instance.signOut();
    }
    await ensureSignedIn();
  }
}
