import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:planty_palace/main.dart';
import 'package:planty_palace/screens/today_screen.dart';
import 'package:planty_palace/widgets/main_bottom_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_repositories.dart';
import 'support/pump.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(clearFakeRepositories);

  testWidgets('a first launch goes from onboarding to Today', (tester) async {
    SharedPreferences.setMockInitialValues({});
    installFakeRepositories(
      plantRepository: FakePlantRepository(plants: [], gardens: []),
    );

    await tester.pumpWidget(const ThicketApp());
    await advance(tester);
    expect(find.byType(MainBottomNavBar), findsNothing);

    await tester.tap(find.text('Skip'));
    await advance(tester);

    expect(find.byType(MainBottomNavBar), findsOneWidget);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text('Add your first plant'), findsOneWidget);
  });
}
