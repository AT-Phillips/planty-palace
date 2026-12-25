import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/screens/main_shell.dart';
import 'package:planty_palace/services/plant_store.dart';
import 'package:planty_palace/widgets/care_task_sheet.dart';
import 'package:planty_palace/widgets/section_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repositories.dart';
import '../support/pump.dart';

/// The daily loop: see what is due, do it, take it back, put it off.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakePlantRepository repository;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = installFakeRepositories();
  });
  tearDown(clearFakeRepositories);

  Finder check(String plant, String done) => find.byWidgetPredicate(
    (w) =>
        w is TaskCheck &&
        w.task.plant.name == plant &&
        w.task.kind.name == done,
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await advance(tester);
  }

  testWidgets('lists only what needs doing, by kind', (tester) async {
    await pumpScreen(tester, const MainShell());

    expect(find.text('4 things to do'), findsOneWidget);
    for (final (heading, count) in [('Water', 3), ('Feed', 1)]) {
      expect(
        find.byWidgetPredicate(
          (w) => w is SectionHeader && w.title == heading && w.count == count,
        ),
        findsOneWidget,
      );
    }
    // Not due for weeks, and not scheduled at all.
    expect(find.text('Snake Plant'), findsNothing);
    expect(find.text('ZZ Plant'), findsNothing);
  });

  testWidgets('a long list goes room by room, and stays that way', (
    tester,
  ) async {
    final base = samplePlants();
    repository = installFakeRepositories(
      plantRepository: FakePlantRepository(
        plants: [
          for (var i = 0; i < 6; i++)
            Plant.fromMap({
              ...base[0].toMap(),
              'name': 'Fern $i',
              'fertilizingIntervalDays': null,
              'gardenId': i < 4 ? 'g1' : 'g2',
            }, id: 'x$i'),
        ],
      ),
    );
    await pumpScreen(tester, const MainShell());
    expect(find.text('Bedroom'), findsOneWidget);

    await tap(tester, find.text('Mark 4 done'));

    expect(repository.calls.last, startsWith('recordCare:x'));
    expect(find.text('2 things to do'), findsOneWidget);
    expect(find.text('Living Room'), findsNothing);
    expect(find.text('Bedroom'), findsOneWidget);
  });

  testWidgets('a quiet week still says what comes next', (tester) async {
    installFakeRepositories(
      plantRepository: FakePlantRepository(
        plants: [
          Plant.fromMap({
            ...samplePlants()[0].toMap(),
            'name': 'Cactus',
            'wateringIntervalDays': 20,
            'lastWatered': DateTime.now().toIso8601String(),
            'fertilizingIntervalDays': null,
          }, id: 'c'),
        ],
      ),
    );
    await pumpScreen(tester, const MainShell());

    expect(find.text('Next up'), findsOneWidget);
    expect(find.text('Water Cactus'), findsOneWidget);
    expect(find.text('In 20 days'), findsOneWidget);
  });

  testWidgets('ticking a task writes once, and undo takes it back', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    final before = repository.plant('p4').lastWatered;

    await tap(tester, check('Pilea', 'water'));
    expect(repository.calls, ['recordCare:p4/water']);
    expect(find.text('3 things to do'), findsOneWidget);
    expect(find.text('Watered Pilea'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(repository.calls.last, 'undoCare:1');
    expect(repository.plant('p4').lastWatered, before);
    expect(find.text('4 things to do'), findsOneWidget);
    expect(find.text('Watered Pilea'), findsNothing);
  });

  testWidgets('something done can be undone after the message has gone, even '
      'once the app has been reopened', (tester) async {
    await pumpScreen(tester, const MainShell());
    final before = repository.plant('p4').lastWatered;
    await tap(tester, check('Pilea', 'water'));

    PlantStore.instance.reset();
    await PlantStore.instance.load();
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Undo: Watered Pilea'));

    expect(repository.plant('p4').lastWatered, before);
    expect(find.text('4 things to do'), findsOneWidget);
    expect(find.text('Watered Pilea'), findsNothing);
  });

  testWidgets('doing one kind of care leaves the other', (tester) async {
    await pumpScreen(tester, const MainShell());

    await tap(tester, check('Fiddle Leaf Fig', 'water'));

    expect(check('Fiddle Leaf Fig', 'water'), findsNothing);
    expect(check('Fiddle Leaf Fig', 'feed'), findsOneWidget);
  });

  testWidgets('mark all is a single write', (tester) async {
    await pumpScreen(tester, const MainShell());

    await tap(tester, find.text('Mark all done'));

    expect(repository.calls, ['recordCare:p1/water,p4/water,p2/water']);
    expect(find.text('1 thing to do'), findsOneWidget);
    expect(find.text('3 of 4 done'), findsOneWidget);
  });

  testWidgets('putting a task off clears it from today', (tester) async {
    await pumpScreen(tester, const MainShell());

    await tap(tester, find.text('Monstera'));
    await tap(tester, find.text('Tomorrow'));

    expect(repository.calls, ['setSnoozes:p2:water']);
    expect(find.text('3 things to do'), findsOneWidget);
    expect(find.text('Water Monstera'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
  });

  testWidgets('a failed save says so and shows the truth again', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    repository.failWrites = true;

    await tap(tester, check('Pilea', 'water'));
    await advance(tester);

    expect(find.text('4 things to do'), findsOneWidget);
    expect(find.text('Could not save that. Please try again.'), findsOneWidget);
  });

  testWidgets('a failed load can be retried', (tester) async {
    final failing = FakePlantRepository.failing();
    installFakeRepositories(plantRepository: failing);
    await pumpScreen(tester, const MainShell());
    expect(find.text('Add your first plant'), findsNothing);

    failing
      ..shouldFail = false
      ..plants = samplePlants();
    await tap(tester, find.text('Try again'));

    expect(find.text('4 things to do'), findsOneWidget);
  });

  testWidgets('says so when there is nothing to do', (tester) async {
    installFakeRepositories(
      plantRepository: FakePlantRepository(plants: caughtUpPlants()),
    );
    await pumpScreen(tester, const MainShell());

    expect(find.text('Nothing to do today'), findsOneWidget);
  });

  testWidgets('saved plants show without waiting for the server', (
    tester,
  ) async {
    final server = Completer<void>();
    repository.slowServer = server.future;
    await pumpScreen(tester, const MainShell());
    expect(find.text('Monstera'), findsWidgets);

    // What the server says then replaces them.
    repository.plants.removeWhere((p) => p.name == 'Monstera');
    server.complete();
    await advance(tester);
    expect(find.text('Monstera'), findsNothing);
  });
}
