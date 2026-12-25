import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/plant.dart';
import '../services/notification_service.dart';
import '../services/perenual_service.dart';
import '../services/plant_store.dart';
import '../utils/app_page_route.dart';
import '../utils/system_bars.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/main_bottom_nav_bar.dart';
import 'add_plant_screen.dart';
import 'diagnose_screen.dart';
import 'explore_screen.dart';
import 'plant_detail_screen.dart';
import 'plant_form_screen.dart';
import 'plants_screen.dart';
import 'today_screen.dart';

/// The app's frame: four tabs, each with one job, and one Add button.
///
///   Today     what needs doing, and nothing else
///   Plants    what you own: plants, Spaces, cuttings
///   Diagnose  something looks wrong
///   Explore   plants you don't own yet, and care guides
///
/// Each tab keeps its own stack of pages, so the bar stays put while you go
/// deeper and a tab is where you left it when you come back. Tapping the
/// current tab returns to its first page.
///
/// A page belongs to one tab. When another tab leads to it (a task on Today to
/// its plant), [openPlant] switches tabs rather than opening a second copy.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// The shell around [context], or null in a test of a single screen.
  static MainShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainShellState>();

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const _today = 0;
  static const _plants = 1;

  int _index = _today;
  final _navigators = List.generate(4, (_) => GlobalKey<NavigatorState>());

  Timer? _midnight;

  PlantStore get _store => PlantStore.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.onError = _showError;
    _store.load();
    NotificationService().onTapped = _showToday;
    _waitForMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // A restart builds the new shell before this one goes away.
    if (_store.onError == _showError) _store.onError = null;
    super.dispose();
  }

  /// With the app left open overnight, "done today" and what's due both move
  /// on by a day.
  void _waitForMidnight() {
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    _midnight = Timer(next.difference(now), () {
      _store.load();
      _waitForMidnight();
    });
  }

  void _showError(String message) {
    if (mounted) showAppSnack(context, message, error: true);
  }

  /// Starts over from Today with nothing remembered, after signing in to or
  /// out of an account.
  void restart() {
    _store.reset();
    Navigator.of(
      context,
    ).pushAndRemoveUntil(appRoute<void>(const MainShell()), (_) => false);
  }

  /// Coming back to the app may mean a new day, or changes made on another
  /// phone.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _store.loadIfStale();
  }

  void _select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == _index) {
      _navigators[index].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _index = index);
    }
  }

  /// A reminder is about what's due, so tapping one leads there.
  void _showToday() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    _navigators[_today].currentState?.popUntil((r) => r.isFirst);
    setState(() => _index = _today);
  }

  /// Shows a plant's page, on the Plants tab.
  void openPlant(String plantId) {
    final navigator = _navigators[_plants].currentState;
    navigator?.popUntil((r) => r.isFirst);
    navigator?.push(appRoute(PlantDetailScreen(plantId: plantId)));
    setState(() => _index = _plants);
  }

  /// Adds a plant, over the whole app, then shows it. Starts by asking what it
  /// is, unless [species] already says.
  Future<void> addPlant({
    PerenualSpeciesSummary? species,
    String? spaceId,
  }) async {
    final saved = await Navigator.of(context).push<Plant>(
      appRoute(
        species == null
            ? AddPlantScreen(spaceId: spaceId)
            : PlantFormScreen(
              species: species.scientificName,
              commonName: species.commonName,
              spaceId: spaceId,
            ),
      ),
    );
    if (saved != null && mounted) openPlant(saved.id!);
  }

  /// Android's back button: up a page, then to Today, then out.
  Future<void> _back() async {
    final navigator = _navigators[_index].currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else if (_index != _today) {
      setState(() => _index = _today);
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    const pages = [
      TodayScreen(),
      PlantsScreen(),
      DiagnoseScreen(),
      ExploreScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < pages.length; i++)
              Navigator(
                key: _navigators[i],
                onGenerateRoute: (_) => appRoute(pages[i]),
              ),
          ],
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: _store,
          builder:
              (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
                value: bottomButtons(onDark: true),
                child: MainBottomNavBar(
                  selectedIndex: _index,
                  dueCount: _store.tasks.where((t) => t.isDue).length,
                  onTap: _select,
                  onAdd: addPlant,
                ),
              ),
        ),
      ),
    );
  }
}
