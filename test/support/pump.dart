import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planty_palace/services/species_library.dart';
import 'package:planty_palace/styles/app_theme.dart';
import 'package:planty_palace/utils/app_scroll_behavior.dart';
import 'package:planty_palace/widgets/main_bottom_nav_bar.dart';
import 'package:planty_palace/widgets/photo_page.dart';
import 'package:planty_palace/widgets/top_bar.dart';

/// Pumps a fixed span rather than settling: the loading shimmer repeats
/// forever, so pumpAndSettle would never return.
Future<void> advance(WidgetTester tester) async {
  await tester.pump();
  // The plant library is loaded in real time, so what waits on it only carries
  // on when real time is allowed to pass.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 5)),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Shows [screen] at phone size, set up the way the app does it.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // Read from the asset bundle, which takes real time.
  await tester.runAsync(SpeciesLibrary.load);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme:
          brightness == Brightness.dark
              ? AppTheme.darkTheme()
              : AppTheme.lightTheme(),
      scrollBehavior: const AppScrollBehavior(),
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
      home: screen,
    ),
  );
  await advance(tester);
}

/// Goes to the tab called [label].
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(MainBottomNavBar),
      matching: find.text(label),
    ),
  );
  await advance(tester);
}

/// The heading of the page on screen, whichever kind of page it is.
Finder title(String text) => find.byWidgetPredicate(
  (w) =>
      (w is TopBar && w.title == text) || (w is PhotoPage && w.title == text),
);

/// The round or plain back button, whichever the page has.
Finder backButton() => find.byTooltip('Back');
