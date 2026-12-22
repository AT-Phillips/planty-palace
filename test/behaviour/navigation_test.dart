import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/screens/main_shell.dart';
import 'package:planty_palace/widgets/main_bottom_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repositories.dart';
import '../support/pump.dart';

/// Every page has one home, tabs stay where they were left, and nothing on
/// screen moves unless there is something more to see.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    installFakeRepositories();
  });
  tearDown(clearFakeRepositories);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await advance(tester);
  }

  int selected(WidgetTester tester) =>
      tester
          .widget<MainBottomNavBar>(find.byType(MainBottomNavBar))
          .selectedIndex;

  Finder title(String text) => find.widgetWithText(AppBar, text);

  testWidgets('a task on Today opens its plant on the Plants tab', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    await tap(tester, find.text('Monstera'));
    await tap(tester, find.text('Open plant page'));

    expect(selected(tester), 1);
    expect(title('Monstera'), findsOneWidget);

    // Back leads to the list of plants, not to Today.
    await tap(tester, find.byType(BackButton));
    expect(title('Plants'), findsOneWidget);
  });

  testWidgets('a tab is where you left it, and tapping it again resets it', (
    tester,
  ) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Pilea'));
    await openTab(tester, 'Explore');
    expect(title('Pilea'), findsNothing);

    await openTab(tester, 'Plants');
    expect(title('Pilea'), findsOneWidget);

    await openTab(tester, 'Plants');
    expect(title('Pilea'), findsNothing);
    expect(title('Plants'), findsOneWidget);
  });

  testWidgets("Android's back goes up, then to Today", (tester) async {
    await pumpScreen(tester, const MainShell());
    await openTab(tester, 'Plants');
    await tap(tester, find.text('Pilea'));

    await tester.binding.handlePopRoute();
    await advance(tester);
    expect(title('Plants'), findsOneWidget);
    expect(selected(tester), 1);

    await tester.binding.handlePopRoute();
    await advance(tester);
    expect(selected(tester), 0);
  });

  group('Scrolling', () {
    /// Drags [y] and checks mid-drag, before anything could spring back.
    Future<double> movedBy(WidgetTester tester, Finder what, double y) async {
      final before = tester.getTopLeft(what).dy;
      final gesture = await tester.startGesture(const Offset(195, 420));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(0, y / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final moved = tester.getTopLeft(what).dy - before;
      await gesture.up();
      await advance(tester);
      return moved;
    }

    testWidgets('a list that fits does not move', (tester) async {
      await pumpScreen(tester, const MainShell());
      final first = find.text('4 things to do');
      expect(await movedBy(tester, first, -300), 0);
      expect(await movedBy(tester, first, 100), 0);
    });

    testWidgets('a long list stops dead at both ends', (tester) async {
      final base = samplePlants();
      installFakeRepositories(
        plantRepository: FakePlantRepository(
          plants: [
            for (var i = 0; i < 30; i++)
              Plant.fromMap({...base[i % 5].toMap(), 'name': 'P$i'}, id: 'x$i'),
          ],
        ),
      );
      await pumpScreen(tester, const MainShell());
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;

      await tester.fling(find.byType(ListView), const Offset(0, -600), 9000);
      var highest = 0.0;
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (position.pixels > highest) highest = position.pixels;
      }
      expect(highest, greaterThan(0));
      expect(highest, lessThanOrEqualTo(position.maxScrollExtent));

      position.jumpTo(position.maxScrollExtent);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      expect(position.pixels, position.maxScrollExtent);
      await advance(tester);
    });
  });
}
