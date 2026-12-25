import 'dart:async';
import 'dart:io';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'firebase_options.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/auth_service.dart';
// Home screen widget disabled for now - see "Later" section of the
// project roadmap. Re-enable this import along with the calls below.
// import 'services/home_widget_service.dart';
import 'services/location_preferences.dart';
import 'services/notification_preferences.dart';
import 'services/notification_service.dart';
import 'services/onboarding_preferences.dart';
import 'services/species_library.dart';
import 'services/theme_controller.dart';
import 'services/unit_preferences.dart';
import 'services/weather_preferences.dart';
import 'styles/app_theme.dart';
import 'utils/app_scroll_behavior.dart';
import 'utils/system_bars.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Phones stay upright; tablets turn. On iPhones Info.plist says the same.
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (Platform.isAndroid &&
      view.display.size.shortestSide / view.display.devicePixelRatio < 600) {
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
  }

  // Lora and Inter ship as assets (see pubspec), so there is never a reason
  // to fetch a face at runtime. Turning fetching off makes that guarantee
  // explicit: if a weight were ever missing from the bundle it fails loudly
  // in development instead of silently adding a network round trip - and a
  // font-flash - to a user's first launch.
  GoogleFonts.config.allowRuntimeFetching = false;

  // Firebase isn't configured for Windows/Linux desktop (used for local dev)
  // - skip there so `flutter run -d windows` keeps working. Any Firebase
  // failure here (e.g. a sign-in provider not yet enabled in the console)
  // must never block app startup - the rest of the app works fine without
  // an authenticated user.
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      debugPrint('Firebase init failed, continuing without it: $e');
    }

    // Attests requests genuinely come from this app before Functions/
    // Firestore/Storage serve them (bug/bot/abuse protection). DeviceCheck
    // provider chosen over App Attest specifically because it needs no
    // Xcode capability/entitlements change - see the project roadmap.
    // Monitor-only for now: enforcement isn't turned on server-side yet.
    try {
      await FirebaseAppCheck.instance.activate(
        appleProvider: AppleProvider.deviceCheck,
        androidProvider: AndroidProvider.playIntegrity,
      );
    } catch (e) {
      debugPrint('App Check activation failed, continuing without it: $e');
    }

    // Not waited for: with no signal it would hold up the first screen, which
    // asks again when it loads.
    unawaited(
      AuthService.instance.ensureSignedIn().catchError(
        (Object e) => debugPrint('Sign-in failed, continuing without it: $e'),
      ),
    );
  }

  await NotificationService().initialize();
  await SpeciesLibrary.load();
  await ThemeController.instance.load();
  await NotificationPreferences.instance.load();
  await WeatherPreferences.instance.load();
  await UnitPreferences.instance.load();
  await LocationPreferences.instance.load();
  await OnboardingPreferences.instance.load();
  NotificationPreferences.instance.onReminderTimeChanged =
      () => NotificationService().refresh();
  NotificationPreferences.instance.onEnabledChanged =
      () => NotificationService().refresh();

  // Home screen widget disabled for now - see "Later" section of the
  // project roadmap.
  // if (Platform.isAndroid || Platform.isIOS) {
  //   HomeWidgetService().refresh();
  //   AppLifecycleListener(
  //     onResume: () => HomeWidgetService().refresh(),
  //   );
  // }

  runApp(const ThicketApp());
}

class ThicketApp extends StatelessWidget {
  const ThicketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.themeMode,
      builder: (context, mode, _) {
        return ValueListenableBuilder<int>(
          valueListenable: ThemeController.instance.backgroundPaletteIndex,
          builder: (context, backgroundIndex, _) {
            return MaterialApp(
              title: 'Thicket',
              theme: AppTheme.lightTheme(paletteIndex: backgroundIndex),
              darkTheme: AppTheme.darkTheme(paletteIndex: backgroundIndex),
              themeMode: mode,
              scrollBehavior: const AppScrollBehavior(),
              builder:
                  (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
                    value: bottomButtons(
                      onDark: Theme.of(context).brightness == Brightness.dark,
                    ),
                    child: child!,
                  ),
              home:
                  OnboardingPreferences.instance.completed.value
                      ? const MainShell()
                      : const OnboardingScreen(),
            );
          },
        );
      },
    );
  }
}
