import 'package:flutter/material.dart';

import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import '../utils/haptics.dart';
import 'app_bottom_sheet.dart';
import 'app_dialogs.dart';
import 'plant_thumbnail.dart';
import 'primitives.dart';

/// Marks [tasks] as done, with a way to take it back.
void completeTasks(BuildContext context, List<CareTask> tasks) {
  if (tasks.isEmpty) return;
  Haptics.medium();
  final undo = PlantStore.instance.complete(tasks);
  final done = tasks.first.kind.pastTense;
  showAppSnack(
    context,
    tasks.length == 1
        ? '${tasks.first.plant.name}: ${done.toLowerCase()}'
        : '$done ${tasks.length} plants',
    onUndo: undo,
  );
}

enum _Choice { done, tomorrow, later, link }

/// Everything about one task: how to do it, mark it done, or put it off.
///
/// [linkLabel] is a quiet last option for going somewhere related, which is
/// the plant's page from Today and the schedule from the plant's page.
Future<void> showCareTaskSheet(
  BuildContext context,
  CareTask task, {
  required String linkLabel,
  required VoidCallback onLink,
}) async {
  final choice = await showAppSheet<_Choice>(
    context,
    builder: (_) => _CareTaskSheet(task: task, linkLabel: linkLabel),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _Choice.done:
      completeTasks(context, [task]);
    case _Choice.tomorrow || _Choice.later:
      final days = choice == _Choice.tomorrow ? 1 : 3;
      PlantStore.instance.snooze(task, days);
      showAppSnack(
        context,
        '${task.plant.name} will be back '
        '${days == 1 ? 'tomorrow' : 'in $days days'}',
      );
    case _Choice.link:
      onLink();
  }
}

class _CareTaskSheet extends StatelessWidget {
  final CareTask task;
  final String linkLabel;

  const _CareTaskSheet({required this.task, required this.linkLabel});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = task.kind;
    final plant = task.plant;
    final last = kind.lastText(plant);

    void choose(_Choice choice) => Navigator.pop(context, choice);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PlantThumbnail(plant: plant, size: 76),
                Gap.md,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${kind.label} ${plant.name}',
                        style: AppTheme.plantNameStyle(context, size: 23),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          kind.dueText(plant),
                          if (last != null) last,
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 13,
                          color: task.isOverdue ? p.coral : p.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              kind.howTo,
              style: TextStyle(fontSize: 14.5, height: 1.5, color: p.inkSoft),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => choose(_Choice.done),
              child: Text(
                kind.doneToday(plant)
                    ? '${kind.pastTense} it again'
                    : 'Mark as ${kind.pastTense.toLowerCase()}',
              ),
            ),
            if (task.isDue) ...[
              const SizedBox(height: 16),
              Text(
                'Not ready yet? Bring it back',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.inkSoft),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => choose(_Choice.tomorrow),
                      child: const Text('Tomorrow'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => choose(_Choice.later),
                      child: const Text('In 3 days'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => choose(_Choice.link),
              child: Text(linkLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// The circle that ticks a task off.
class TaskCheck extends StatelessWidget {
  final CareTask task;

  const TaskCheck({super.key, required this.task});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Mark ${task.plant.name} ${task.kind.pastTense.toLowerCase()}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => completeTasks(context, [task]),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color:
                    task.isOverdue
                        ? p.coral
                        : task.isDue
                        ? task.kind.color(p)
                        : p.line,
                width: 2,
              ),
            ),
            child: Icon(
              task.kind.icon,
              size: 18,
              color: (task.isOverdue ? p.coral : task.kind.color(p)).withValues(
                alpha: task.isDue ? 1 : 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
