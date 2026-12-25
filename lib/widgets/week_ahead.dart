import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import '../utils/haptics.dart';
import 'plant_thumbnail.dart';
import 'primitives.dart';
import 'section_header.dart';

/// The next seven days in a row, each marked with what it holds. Tapping one
/// lists its jobs underneath. In a quiet week, whatever comes next instead.
class WeekAhead extends StatefulWidget {
  final List<CareTask> tasks;
  final ValueChanged<CareTask> onOpen;

  const WeekAhead({super.key, required this.tasks, required this.onOpen});

  @override
  State<WeekAhead> createState() => _WeekAheadState();
}

class _WeekAheadState extends State<WeekAhead> {
  int? _picked;

  static const _letters = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  Widget _row(CareTask task) => AppRow(
    padding: const EdgeInsets.symmetric(horizontal: Gap.screen, vertical: 7),
    leading: PlantThumbnail(plant: task.plant, size: 42),
    title: '${task.kind.label} ${task.plant.name}',
    subtitle: task.kind.dueText(task.plant),
    trailing: Icon(
      task.kind.icon,
      size: 20,
      color: task.kind.color(context.palette),
    ),
    onTap: () => widget.onOpen(task),
  );

  Widget _nextUp() {
    // With work to do today, weeks away can wait.
    if (widget.tasks.any((t) => t.isDue)) return const SizedBox.shrink();
    // Tasks come most urgent first.
    final later = widget.tasks.where((t) => t.dueIn > 7).take(3).toList();
    if (later.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: Gap.screen),
            child: SectionHeader(
              'Next up',
              padding: EdgeInsets.only(bottom: 4),
            ),
          ),
          for (final task in later) _row(task),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final byDay = <int, List<CareTask>>{};
    for (final t in widget.tasks) {
      if (t.dueIn >= 1 && t.dueIn <= 7) (byDay[t.dueIn] ??= []).add(t);
    }
    if (byDay.isEmpty) return _nextUp();

    // The first day with something on it, until one is picked.
    final first = byDay.keys.reduce((a, b) => a < b ? a : b);
    final day = _picked ?? first;
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: Gap.screen),
            child: SectionHeader('The week ahead'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.screen - 6),
            // Seven to a row only works if they stay the size they are.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Row(
                children: [
                  for (var d = 1; d <= 7; d++)
                    Expanded(
                      child: _Day(
                        name:
                            _letters[DateTime(
                                  now.year,
                                  now.month,
                                  now.day + d,
                                ).weekday -
                                1],
                        number: DateTime(now.year, now.month, now.day + d).day,
                        tasks: byDay[d] ?? const [],
                        selected: d == day,
                        onTap: () {
                          Haptics.selection();
                          setState(() => _picked = d);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (byDay[day] == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.screen,
                      10,
                      Gap.screen,
                      10,
                    ),
                    child: Text(
                      'Nothing due that day.',
                      style: TextStyle(fontSize: 14, color: p.inkSoft),
                    ),
                  ),
                for (final task in byDay[day] ?? const <CareTask>[]) _row(task),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  final String name;
  final int number;
  final List<CareTask> tasks;
  final bool selected;
  final VoidCallback onTap;

  const _Day({
    required this.name,
    required this.number,
    required this.tasks,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kinds =
        {for (final t in tasks) t.kind}.toList()
          ..sort((a, b) => a.index - b.index);
    final n = tasks.length;
    return Semantics(
      button: true,
      selected: selected,
      label: '$name $number, ${n == 0 ? 'nothing' : '$n to do'}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.card : p.card.withValues(alpha: 0),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(5),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(5),
            ),
          ),
          child: Column(
            children: [
              Text(name, style: TextStyle(fontSize: 11.5, color: p.inkSoft)),
              const SizedBox(height: 3),
              Text(
                '$number',
                style: AppTheme.plantNameStyle(
                  context,
                  size: 19,
                ).copyWith(color: n == 0 ? p.inkFaint : p.ink),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final kind in kinds)
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: kind.color(p),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
