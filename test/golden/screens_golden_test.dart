@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/screens/edit_profile_screen.dart';
import 'package:planty_palace/screens/main_shell.dart';
import 'package:planty_palace/screens/onboarding_screen.dart';
import 'package:planty_palace/styles/thicket_icons.dart';
import 'package:planty_palace/widgets/species_search_results.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repositories.dart';
import '../support/pump.dart';

/// Renders each main screen at phone size and writes a PNG, so the design can
/// actually be *looked at* rather than only reasoned about from code.
///
///     flutter test test/golden --run-skipped --update-goldens
///
/// Tagged, and excluded from the default run by dart_test.yaml: the PNGs show
/// today's date in places, so they are for review, not a regression gate.
/// Every screen is reached by tapping through the real app, tab bar and all.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // Without this every icon is drawn as an empty box.
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('ThicketIcons')
      ..addFont(rootBundle.load('assets/fonts/ThicketIcons.ttf'))).load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeRepositories();
  });
  tearDown(clearFakeRepositories);

  Future<void> shoot(WidgetTester tester, String name) async {
    // Pictures are decoded in real time, which a test has to let pass.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final image = (e.widget as Image).image;
        if (image is! NetworkImage) {
          await precacheImage(image, e, onError: (_, _) {});
        }
      }
    });
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/$name.png'),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await advance(tester);
    await tester.tap(finder.first);
    await advance(tester);
  }

  /// Opens the app, does [steps], and renders where that ends up.
  void screen(
    String name,
    Future<void> Function(WidgetTester tester) steps, {
    Brightness brightness = Brightness.light,
    double textScale = 1,
    Size size = const Size(390, 844),
    void Function()? before,
  }) {
    testWidgets(name, (tester) async {
      before?.call();
      await pumpScreen(
        tester,
        const MainShell(),
        brightness: brightness,
        textScale: textScale,
        size: size,
      );
      await steps(tester);
      await shoot(tester, name);
    });
  }

  Future<void> nothing(WidgetTester tester) async {}
  Future<void> Function(WidgetTester) tab(String label) =>
      (tester) => openTab(tester, label);
  Future<void> Function(WidgetTester) then(
    Future<void> Function(WidgetTester) first,
    List<String> taps,
  ) => (tester) async {
    await first(tester);
    for (final text in taps) {
      await tap(tester, find.text(text));
    }
  };

  screen('today', nothing);
  screen('today_dark', nothing, brightness: Brightness.dark);
  screen('today_large_text', nothing, textScale: 1.6);
  screen(
    'today_caught_up',
    nothing,
    before:
        () => installFakeRepositories(
          plantRepository: FakePlantRepository(plants: caughtUpPlants()),
        ),
  );
  screen(
    'today_empty',
    nothing,
    before:
        () => installFakeRepositories(
          plantRepository: FakePlantRepository(plants: [], gardens: []),
        ),
  );
  screen(
    'today_error',
    nothing,
    before:
        () => installFakeRepositories(
          plantRepository: FakePlantRepository.failing(),
        ),
  );
  screen('today_40_plants', nothing, before: () => _forty());
  screen('today_task', then(nothing, ['Monstera']));
  screen('today_done', (tester) async {
    await tap(tester, find.text('Mark all done'));
  });
  screen('settings', (tester) => tap(tester, find.byTooltip('Settings')));
  screen('plants', tab('Plants'));
  screen('plants_dark', tab('Plants'), brightness: Brightness.dark);
  screen('plants_large_text', tab('Plants'), textScale: 1.6);
  screen('plants_40', tab('Plants'), before: () => _forty());
  screen('spaces', then(tab('Plants'), ['Spaces']));
  screen('space', then(tab('Plants'), ['Spaces', 'Living Room']));
  screen('cuttings', then(tab('Plants'), ['Cuttings']));
  screen('cutting', then(tab('Plants'), ['Cuttings', 'Pothos cutting']));
  screen('cutting_form', (tester) async {
    await then(tab('Plants'), ['Cuttings'])(tester);
    await tap(tester, find.byTooltip('New cutting'));
  });
  screen('plant_care', then(tab('Plants'), ['Fiddle Leaf Fig']));
  screen(
    'plant_care_dark',
    then(tab('Plants'), ['Fiddle Leaf Fig']),
    brightness: Brightness.dark,
  );
  screen('plant_journal', then(tab('Plants'), ['Fiddle Leaf Fig', 'Journal']));
  screen('plant_about', then(tab('Plants'), ['Fiddle Leaf Fig', 'About']));
  screen('plant_edit', (tester) async {
    await then(tab('Plants'), ['Fiddle Leaf Fig'])(tester);
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Edit'));
  });

  screen('add', (tester) => tap(tester, find.byIcon(ThicketIcons.add)));
  screen('add_search', (tester) async {
    await tap(tester, find.byIcon(ThicketIcons.add));
    await tester.enterText(find.byType(TextField).first, 'snake');
    await advance(tester);
  });
  screen('add_details', (tester) async {
    await tap(tester, find.byIcon(ThicketIcons.add));
    await tap(tester, find.text('Monstera'));
  });

  screen('diagnose', tab('Diagnose'));
  screen('diagnose_problem', then(tab('Diagnose'), ['Yellow leaves']));

  screen('explore', tab('Explore'));
  screen('explore_dark', tab('Explore'), brightness: Brightness.dark);
  screen('explore_large_text', tab('Explore'), textScale: 1.6);
  screen('explore_list', then(tab('Explore'), ['Safe for pets']));
  screen('species', (tester) async {
    await then(tab('Explore'), ['Safe for pets'])(tester);
    await tap(tester, find.byType(SpeciesTile).hitTestable());
  });
  screen('wishlist', (tester) async {
    await openTab(tester, 'Explore');
    await tap(tester, find.byTooltip('Wishlist'));
  });

  testWidgets('profile', (tester) async {
    await pumpScreen(tester, const EditProfileScreen());
    await shoot(tester, 'profile');
    await tap(tester, find.text('I already have one'));
    await shoot(tester, 'profile_sign_in');
  });

  for (final (name, size) in const [
    ('onboarding', Size(390, 844)),
    ('small_onboarding', Size(320, 568)),
  ]) {
    testWidgets(name, (tester) async {
      await pumpScreen(tester, const OnboardingScreen(), size: size);
      for (var i = 1; i <= 3; i++) {
        await shoot(tester, '${name}_$i');
        if (i < 3) await tap(tester, find.text('Next'));
      }
    });
  }

  // The narrowest iPhone still supported.
  screen('small_today', nothing, size: const Size(320, 568));
  screen(
    'small_plant_care',
    then(tab('Plants'), ['Fiddle Leaf Fig']),
    size: const Size(320, 568),
  );
  screen(
    'plant_care_large_text',
    then(tab('Plants'), ['Fiddle Leaf Fig']),
    textScale: 1.6,
  );
  screen('diagnose_dark', tab('Diagnose'), brightness: Brightness.dark);
  screen('diagnose_large_text', tab('Diagnose'), textScale: 1.6);
  screen('small_diagnose', tab('Diagnose'), size: const Size(320, 568));
  screen('small_plants', tab('Plants'), size: const Size(320, 568));
  screen('small_explore', tab('Explore'), size: const Size(320, 568));
}

/// A collection the size of a keen plant owner's.
void _forty() {
  final base = samplePlants();
  installFakeRepositories(
    plantRepository: FakePlantRepository(
      plants: [
        for (var i = 0; i < 40; i++)
          Plant.fromMap({
            ...base[i % 5].toMap(),
            'name': '${base[i % 5].name} ${i + 1}',
          }, id: 'x$i'),
      ],
    ),
  );
}
