import 'package:flutter/foundation.dart';
import 'package:planty_palace/main.dart' as app;

/// Runs the app as it behaves on an iPhone, for checking on an Android
/// emulator from a computer that can't run Apple's simulator:
///
///     flutter run -t tool/ios_look.dart
///
/// Covers Flutter's own iOS behavior (page transitions, swipe back, text
/// editing, adaptive controls). Anything done by iOS itself, such as
/// notifications and the photo picker, still needs an iPhone.
Future<void> main() async {
  // After startup, because Firebase picks its settings by platform.
  await app.main();
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
}
