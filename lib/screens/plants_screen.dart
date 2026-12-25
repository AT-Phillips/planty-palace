import 'package:flutter/material.dart';

import '../models/garden.dart';
import '../models/plant.dart';
import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/plant_grid.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/search_field.dart';
import '../widgets/shimmer.dart';
import 'cutting_form_screen.dart';
import 'cuttings_view.dart';
import 'main_shell.dart';
import 'plant_detail_screen.dart';
import 'space_screen.dart';
import '../styles/thicket_icons.dart';

enum _Sort { name, newest }

/// Everything you own: plants, the Spaces they live in, and cuttings.
class PlantsScreen extends StatefulWidget {
  const PlantsScreen({super.key});

  @override
  State<PlantsScreen> createState() => _PlantsScreenState();
}

class _PlantsScreenState extends State<PlantsScreen> {
  static const _spacesTab = 1;
  static const _cuttingsTab = 2;

  final _search = TextEditingController();
  final _cuttings = GlobalKey<CuttingsViewState>();
  int _tab = 0;
  _Sort _sort = _Sort.name;

  PlantStore get _store => PlantStore.instance;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickSort() async {
    final choice = await showAppActionSheet<_Sort>(
      context,
      title: 'Sort plants by',
      actions: [
        for (final (sort, label) in const [
          (_Sort.name, 'Name'),
          (_Sort.newest, 'Newest first'),
        ])
          AppSheetAction(
            icon:
                sort == _sort
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
            label: label,
            value: sort,
          ),
      ],
    );
    if (choice != null) setState(() => _sort = choice);
  }

  Future<void> _addSpace() async {
    final name = await showAppPrompt(
      context,
      title: 'New space',
      hintText: 'Living room, balcony…',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    try {
      await _store.addSpace(name);
    } catch (e) {
      debugPrint('Failed to create a Space: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't create that Space.", error: true);
      }
    }
  }

  Future<void> _addCutting() async {
    final saved = await Navigator.of(
      context,
      rootNavigator: true,
    ).push(appRoute<Object?>(const CuttingFormScreen()));
    if (saved != null) _cuttings.currentState?.load();
  }

  List<Plant> _visiblePlants() {
    final query = _search.text.trim().toLowerCase();
    final plants = [
      for (final p in _store.plants)
        if (query.isEmpty ||
            '${p.name} ${p.species}'.toLowerCase().contains(query))
          p,
    ];
    switch (_sort) {
      case _Sort.name:
        plants.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _Sort.newest:
        plants.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
    }
    return plants;
  }

  Widget _plantsView() {
    if (_store.plants.isEmpty) {
      return EmptyState(
        icon: ThicketIcons.plants,
        title: 'No plants yet',
        message: 'Add one from a photo or by name.',
        actionLabel: 'Add a plant',
        onAction: () => MainShell.of(context)?.addPlant(),
      );
    }
    final plants = _visiblePlants();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 12),
          child: SearchField(
            controller: _search,
            hintText: 'Search your plants',
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child:
              plants.isEmpty
                  ? EmptyState(
                    icon: ThicketIcons.explore,
                    title: 'No matches',
                    message:
                        'None of your plants match "${_search.text.trim()}".',
                  )
                  : PlantGrid(
                    plants: plants,
                    onTap:
                        (plant) => Navigator.push(
                          context,
                          appRoute(PlantDetailScreen(plantId: plant.id!)),
                        ),
                  ),
        ),
      ],
    );
  }

  Widget _spacesView() {
    if (_store.spaces.isEmpty) {
      return EmptyState(
        icon: ThicketIcons.space,
        title: 'No spaces yet',
        message:
            'A Space is somewhere plants live: a room, a windowsill, the '
            'balcony.',
        actionLabel: 'Create a space',
        onAction: _addSpace,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 24),
      itemCount: _store.spaces.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final space = _store.spaces[i];
        return _SpaceCard(
          space: space,
          plants: _store.plantsIn(space.id!),
          onTap:
              () => Navigator.push(
                context,
                appRoute(SpaceScreen(spaceId: space.id!)),
              ),
        );
      },
    );
  }

  Widget _body() {
    // Cuttings look after their own loading.
    if (_tab == _cuttingsTab) {
      return CuttingsView(key: _cuttings, onAdd: _addCutting);
    }
    if (!_store.loaded) return const PlantGridSkeleton();
    if (_store.failed) {
      return AppErrorView(
        message:
            'Your plants could not be loaded. Check your connection and try '
            'again.',
        onRetry: _store.load,
      );
    }
    return _tab == _spacesTab ? _spacesView() : _plantsView();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder:
          (context, _) => Scaffold(
            appBar: TopBar(
              title: 'Plants',
              actions: [
                if (_tab == _spacesTab)
                  IconButton(
                    onPressed: _addSpace,
                    tooltip: 'New space',
                    icon: const Icon(ThicketIcons.add),
                  )
                else if (_tab == _cuttingsTab)
                  IconButton(
                    onPressed: _addCutting,
                    tooltip: 'New cutting',
                    icon: const Icon(ThicketIcons.add),
                  )
                else if (_store.plants.length > 1)
                  IconButton(
                    onPressed: _pickSort,
                    tooltip: 'Sort',
                    icon: const Icon(ThicketIcons.sort),
                  ),
                const SizedBox(width: 8),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.screen,
                    4,
                    Gap.screen,
                    14,
                  ),
                  child: SegmentedTabs(
                    labels: const ['Plants', 'Spaces', 'Cuttings'],
                    selected: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
                Expanded(child: _body()),
              ],
            ),
          ),
    );
  }
}

/// A Space, shown by the plants in it.
class _SpaceCard extends StatelessWidget {
  final Garden space;
  final List<Plant> plants;
  final VoidCallback onTap;

  const _SpaceCard({
    required this.space,
    required this.plants,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = plants.length;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
      radius: AppRadius.xl,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  space.name,
                  style: AppTheme.plantNameStyle(context, size: 20),
                ),
              ),
              Text(
                n == 0 ? 'No plants yet' : '$n plant${n == 1 ? '' : 's'}',
                style: TextStyle(fontSize: 14, color: p.inkSoft),
              ),
              const SizedBox(width: 2),
              Icon(ThicketIcons.chevron, size: 20, color: p.inkFaint),
            ],
          ),
          if (n > 0) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) {
                const shown = 4;
                final side = (box.maxWidth - 10 * (shown - 1)) / shown;
                return Row(
                  children: [
                    for (final (i, plant) in plants.take(shown).indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      PlantThumbnail(
                        key: ValueKey(plant.id),
                        plant: plant,
                        size: side,
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
