import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/screens/main_shell.dart';
import 'package:planty_palace/styles/thicket_icons.dart';
import 'package:planty_palace/widgets/main_bottom_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repositories.dart';
import '../support/pump.dart';

/// Adding, editing and moving plants, from the first tap to what is saved.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakePlantRepository repository;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = installFakeRepositories();
  });
  tearDown(clearFakeRepositories);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await advance(tester);
  }

  final add = find.descendant(
    of: find.byType(MainBottomNavBar),
    matching: find.byIcon(ThicketIcons.add),
  );

  testWidgets('a plant can be added by name, without a photo', (tester) async {
    await pumpScreen(tester, const MainShell());
    await tap(tester, add);
    await tester.enterText(find.byType(TextField).first, 'pothos');
    await advance(tester);
    await tap(tester, find.text('Golden Pothos'));
    expect(title('Plant details'), findsOneWidget);

    await tap(tester, find.text('Last watered'));
    await tap(tester, find.text('Yesterday'));
    await tap(tester, find.text('Add plant'));

    final saved = repository.plants.last;
    expect(saved.name, 'Golden Pothos');
    expect(saved.species, 'Epipremnum aureum');
    expect(saved.gardenId, 'g1');
    expect(saved.wateringIntervalDays, 8);
    expect(
      DateTime.now().difference(DateTime.parse(saved.lastWatered!)).inHours,
      inInclusiveRange(22, 26),
    );
    // It ends on the new plant's page, with the bar back.
    expect(title('Golden Pothos'), findsOneWidget);
    expect(find.byType(MainBottomNavBar), findsOneWidget);
  });

  testWidgets('a plant the library has never heard of can still be added', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    await tap(tester, add);
    await tester.enterText(find.byType(TextField).first, 'Qqzzx');
    await advance(tester);
    await tap(tester, find.text('Use "Qqzzx"'));
    await tap(tester, find.text('Add plant'));

    expect(repository.plants.last.name, 'Qqzzx');
    expect(repository.plants.last.wateringIntervalDays, 7);
    expect(title('Qqzzx'), findsOneWidget);
  });

  testWidgets('editing returns to the plant, moved to its new Space', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Pilea'));
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Edit'));

    await tester.enterText(find.byType(TextField).first, 'Penny');
    await tap(tester, find.text('Space'));
    await tap(tester, find.text('Living Room'));
    await tap(tester, find.text('Save changes'));

    expect(repository.calls, ['updatePlant:p4']);
    expect(repository.plant('p4').name, 'Penny');
    expect(repository.plant('p4').gardenId, 'g1');
    expect(repository.plant('p4').wateringIntervalDays, 8);
    expect(title('Penny'), findsOneWidget);
    expect(
      find.textContaining('Living Room', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('deleting a Space keeps its plants', (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Spaces'));
    await tap(tester, find.text('Bedroom'));
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Delete Space'));
    expect(find.text('Its plants move to Living Room.'), findsOneWidget);
    await tap(tester, find.text('Delete Space').last);

    expect(repository.calls, ['deleteGarden:g2>g1']);
    expect(find.text('Bedroom'), findsNothing);
    expect(find.text('5 plants'), findsOneWidget);
  });

  testWidgets('search narrows the plants', (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tester.enterText(find.byType(TextField).first, 'dracaena');
    await advance(tester);

    expect(find.text('Snake Plant'), findsOneWidget);
    expect(find.text('Pilea'), findsNothing);
  });

  testWidgets('a rooted cutting becomes a plant', (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Cuttings'));
    await tap(tester, find.text('Pothos cutting'));
    await tap(tester, find.text("It's rooted: make it a plant"));
    await tap(tester, find.text('Add plant'));

    expect(repository.plants.last.species, 'Epipremnum aureum');
    expect(title('Golden Pothos'), findsOneWidget);

    await openTab(tester, 'Plants');
    expect(find.text('Now a plant'), findsNWidgets(2));
  });

  testWidgets('a cutting with a name of its own keeps it', (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Cuttings'));
    await tap(tester, find.text('Pothos cutting'));
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Edit'));
    await tester.enterText(find.byType(TextField).first, 'Junior');
    await tap(tester, find.text('Save changes'));
    await tap(tester, find.text("It's rooted: make it a plant"));
    await tap(tester, find.text('Add plant'));

    expect(repository.plants.last.name, 'Junior');
  });

  testWidgets('a symptom can be searched for in plain words', (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Diagnose');
    await tester.enterText(find.byType(TextField).last, 'yellow');
    await advance(tester);

    expect(find.text('Yellow leaves'), findsOneWidget);
    expect(find.text('Not growing'), findsNothing);
  });
}
