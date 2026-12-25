import 'package:flutter/material.dart';

import '../models/plant.dart';
import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../utils/care_task.dart';
import '../utils/care_kind.dart';
import '../utils/haptics.dart';
import 'plant_thumbnail.dart';
import 'primitives.dart';

/// Plants as photos, two to a row, each with what it needs next.
class PlantGrid extends StatelessWidget {
  final List<Plant> plants;
  final ValueChanged<Plant> onTap;

  const PlantGrid({super.key, required this.plants, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Room for two lines of caption at whatever text size the phone uses.
    final caption = 14 + MediaQuery.textScalerOf(context).scale(43);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 600 ? 4 : 2;
        final width =
            (constraints.maxWidth - Gap.screen * 2 - 14 * (columns - 1)) /
            columns;
        return RefreshIndicator.adaptive(
          onRefresh: PlantStore.instance.load,
          child: GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gap.screen, 2, Gap.screen, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 20,
              crossAxisSpacing: 14,
              mainAxisExtent: width + caption,
            ),
            itemCount: plants.length,
            itemBuilder:
                (context, i) => _Tile(
                  key: ValueKey(plants[i].id),
                  plant: plants[i],
                  onTap: () => onTap(plants[i]),
                ),
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final Plant plant;
  final VoidCallback onTap;

  const _Tile({super.key, required this.plant, required this.onTap});

  /// "Water", "Water and feed", "Water, feed and prune".
  static String _all(List<CareKind> kinds) {
    final names = [for (final k in kinds) k.label.toLowerCase()];
    final last = names.removeLast();
    final text = names.isEmpty ? last : '${names.join(', ')} and $last';
    return text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tasks = careTasksFor([plant]);
    final next = tasks.isEmpty ? null : tasks.first;
    final due = [
      for (final t in tasks)
        if (t.isDue) t.kind,
    ]..sort((a, b) => a.index - b.index);
    final status =
        next == null
            ? 'No schedule'
            : due.isNotEmpty
            ? '${_all(due)} now'
            : '${next.kind.label} '
                '${next.kind.dueText(plant).toLowerCase()}';

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: PlantThumbnail(plant: plant, size: double.infinity),
            ),
            const SizedBox(height: 8),
            Text(
              plant.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.plantNameStyle(context, size: 17),
            ),
            const SizedBox(height: 1),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    next?.isDue ?? false ? FontWeight.w600 : FontWeight.w400,
                color:
                    next?.isOverdue ?? false
                        ? p.coral
                        : next?.isDue ?? false
                        ? p.fern
                        : p.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
