import 'package:flutter/material.dart';

import '../models/garden.dart';
import '../services/plant_store.dart';
import '../utils/app_page_route.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/plant_grid.dart';
import 'main_shell.dart';
import 'plant_detail_screen.dart';

/// The plants in one Space.
class SpaceScreen extends StatelessWidget {
  final String spaceId;

  const SpaceScreen({super.key, required this.spaceId});

  PlantStore get _store => PlantStore.instance;

  Future<void> _rename(BuildContext context, Garden space) async {
    final name = await showAppPrompt(
      context,
      title: 'Rename Space',
      initialValue: space.name,
    );
    if (name == null || name == space.name) return;
    try {
      await _store.renameSpace(space, name);
    } catch (e) {
      debugPrint('Failed to rename a Space: $e');
      if (context.mounted) {
        showAppSnack(context, "Couldn't rename that Space.", error: true);
      }
    }
  }

  Future<void> _delete(BuildContext context, Garden space) async {
    final others = _store.spaces.where((s) => s.id != space.id).toList();
    final plants = _store.plantsIn(space.id!).length;
    if (others.isEmpty) {
      showAppSnack(
        context,
        'This is your only Space. Rename it, or create another one first.',
      );
      return;
    }

    var moveTo = others.first;
    if (plants > 0 && others.length > 1) {
      final choice = await showAppActionSheet<Garden>(
        context,
        title: 'Move its plants where?',
        message:
            '${space.name} will be deleted. '
            '${plants == 1 ? 'Its plant is' : 'Its $plants plants are'} kept.',
        actions: [
          for (final s in others)
            AppSheetAction(
              icon: Icons.meeting_room_outlined,
              label: s.name,
              value: s,
            ),
        ],
      );
      if (choice == null || !context.mounted) return;
      moveTo = choice;
    } else {
      final confirmed = await showAppConfirm(
        context,
        title: 'Delete ${space.name}?',
        message:
            plants == 0
                ? 'There are no plants in it.'
                : 'Its plants move to ${moveTo.name}.',
        confirmLabel: 'Delete Space',
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
    }

    try {
      await _store.deleteSpace(space, moveTo: moveTo);
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Failed to delete a Space: $e');
      if (context.mounted) {
        showAppSnack(context, "Couldn't delete that Space.", error: true);
      }
    }
  }

  Future<void> _menu(BuildContext context, Garden space) async {
    final choice = await showAppActionSheet<String>(
      context,
      title: space.name,
      actions: const [
        AppSheetAction(
          icon: Icons.edit_outlined,
          label: 'Rename',
          value: 'rename',
        ),
        AppSheetAction(
          icon: Icons.delete_outline,
          label: 'Delete Space',
          value: 'delete',
          destructive: true,
        ),
      ],
    );
    if (!context.mounted) return;
    if (choice == 'rename') await _rename(context, space);
    if (choice == 'delete' && context.mounted) await _delete(context, space);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final space = _store.space(spaceId);
        if (space == null) return const Scaffold(appBar: TopBar(title: ''));
        final plants = _store.plantsIn(
          spaceId,
        )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return Scaffold(
          appBar: TopBar(
            title: space.name,
            actions: [
              IconButton(
                onPressed: () => _menu(context, space),
                tooltip: 'More',
                icon: const Icon(Icons.more_horiz_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body:
              plants.isEmpty
                  ? EmptyState(
                    icon: Icons.meeting_room_outlined,
                    title: 'Nothing here yet',
                    message:
                        "Add a plant to ${space.name}, or move one here from "
                        "the plant's own Edit page.",
                    actionLabel: 'Add a plant here',
                    onAction:
                        () => MainShell.of(context)?.addPlant(spaceId: spaceId),
                  )
                  : PlantGrid(
                    plants: plants,
                    onTap:
                        (plant) => Navigator.push(
                          context,
                          appRoute(PlantDetailScreen(plantId: plant.id!)),
                        ),
                  ),
        );
      },
    );
  }
}
