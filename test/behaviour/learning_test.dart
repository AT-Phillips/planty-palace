import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/screens/main_shell.dart';
import 'package:planty_palace/utils/care_kind.dart';
import 'package:planty_palace/widgets/care_task_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repositories.dart';
import '../support/pump.dart';

/// Schedules that learn from when care is really given.
Plant _pothos({
  int every = 7,
  int ago = 10,
  List<int> gaps = const [],
  Map<String, String> snoozes = const {},
}) => Plant(
  id: 'p1',
  name: 'Pothos',
  species: 'Epipremnum aureum',
  imagePath: '',
  careInstructions: '',
  gardenId: 'g1',
  lastWatered: daysAgo(ago),
  wateringIntervalDays: every,
  gaps: {if (gaps.isNotEmpty) 'water': gaps},
  snoozes: snoozes,
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(clearFakeRepositories);

  group('What would suit a plant better', () {
    int? suggested(int every, List<int> gaps) =>
        CareKind.water.suggestInterval(_pothos(every: every, gaps: gaps));

    test('needs three times to go on', () {
      expect(suggested(7, []), isNull);
      expect(suggested(7, [11, 11]), isNull);
      expect(suggested(7, [11, 11, 11]), 11);
    });

    test('ignores small differences and one odd week', () {
      expect(suggested(7, [8, 8, 8]), isNull);
      expect(suggested(14, [15, 16, 16]), isNull);
      expect(suggested(7, [7, 7, 21, 7, 7]), isNull);
    });

    test('works in both directions, on what happened lately', () {
      expect(suggested(10, [6, 6, 6]), 6);
      expect(suggested(7, [30, 11, 11, 11, 11, 11]), 11);
    });

    test('says nothing about care that is switched off', () {
      expect(
        CareKind.feed.suggestInterval(_pothos(gaps: [11, 11, 11])),
        isNull,
      );
    });
  });

  test('gaps are kept to the last six, and survive being saved', () {
    final plant = _pothos(ago: 9, gaps: [1, 2, 3, 4, 5, 6]);
    final after = CareKind.water.withPerformed(plant, DateTime.now());
    expect(after.gaps['water'], [2, 3, 4, 5, 6, 9]);
    expect(Plant.fromMap(after.toMap(), id: 'p1').gaps, after.gaps);
  });

  test('doing it twice in a day is not a gap', () {
    final plant = _pothos(ago: 0, gaps: [7]);
    final after = CareKind.water.withPerformed(plant, DateTime.now());
    expect(after.gaps['water'], [7]);
  });

  testWidgets('it is offered on Today, and only changed when accepted', (
    tester,
  ) async {
    final repository = FakePlantRepository(
      plants: [
        _pothos(ago: 0, gaps: [11, 11, 11]),
      ],
    );
    installFakeRepositories(plantRepository: repository);
    await pumpScreen(tester, const MainShell());
    expect(find.textContaining('11 days'), findsWidgets);
    expect(repository.plant('p1').wateringIntervalDays, 7);

    await tester.tap(find.textContaining('Change to'));
    await advance(tester);

    expect(repository.plant('p1').wateringIntervalDays, 11);
    expect(repository.plant('p1').gaps, isEmpty);
    expect(find.textContaining('Change to'), findsNothing);
  });

  testWidgets('undoing care forgets the gap it added', (tester) async {
    final repository = FakePlantRepository(
      plants: [
        _pothos(gaps: [8]),
      ],
    );
    installFakeRepositories(plantRepository: repository);
    await pumpScreen(tester, const MainShell());

    await tester.tap(find.byType(TaskCheck));
    await advance(tester);
    expect(repository.plant('p1').gaps['water'], [8, 10]);

    await tester.tap(find.text('Undo'));
    await advance(tester);
    expect(repository.plant('p1').gaps['water'], [8]);
  });
}
