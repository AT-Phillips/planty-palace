import 'package:flutter/material.dart';

import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import '../widgets/account_button.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/care_task_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/section_header.dart';
import '../widgets/shimmer.dart';
import '../widgets/weather_appbar_chip.dart';
import 'main_shell.dart';

/// What needs doing: due now, then the week ahead, then what's been done.
///
/// Only tasks live here. Browsing plants is the Plants tab's job, so a plant
/// that needs nothing doesn't appear.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  static const _daysAhead = 7;
  static const _aheadShown = 5;

  bool _showAllAhead = false;

  PlantStore get _store => PlantStore.instance;

  void _open(CareTask task) => showCareTaskSheet(
    context,
    task,
    linkLabel: 'Open plant page',
    onLink: () => MainShell.of(context)?.openPlant(task.plant.id!),
  );

  Widget _summary(int due, int done) {
    final p = context.palette;
    final total = due + done;
    final headline =
        due > 0
            ? '$due thing${due == 1 ? '' : 's'} to do'
            : done > 0
            ? 'All done for today'
            : 'Nothing to do today';

    return AppCard(
      color: due > 0 ? p.card : p.fernSoft,
      flat: due == 0,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  style: AppTheme.plantNameStyle(context, size: 22),
                ),
              ),
              if (due == 0)
                Icon(Icons.check_circle_rounded, color: p.fern, size: 26),
            ],
          ),
          if (due > 0) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: done / total,
                minHeight: 6,
                color: p.fern,
                backgroundColor: p.ground2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$done of $total done',
              style: TextStyle(fontSize: 13, color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }

  /// All the watering together, then all the feeding: how you'd actually walk
  /// round the house with a can.
  Widget _dueGroup(CareKind kind, List<CareTask> tasks) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            '${kind.label} · ${tasks.length}',
            action:
                tasks.length > 1
                    ? SectionAction(
                      label: 'Mark all done',
                      icon: Icons.done_all_rounded,
                      onPressed: () => completeTasks(context, tasks),
                    )
                    : null,
          ),
          RowCard(
            dividerIndent: 70,
            children: [
              for (final task in tasks)
                AppRow(
                  padding: const EdgeInsets.fromLTRB(12, 9, 5, 9),
                  leading: PlantThumbnail(
                    plant: task.plant,
                    size: 44,
                    borderRadius: AppRadius.smAll,
                  ),
                  title: task.plant.name,
                  serifTitle: true,
                  subtitle: [
                    kind.dueText(task.plant),
                    if (_store.space(task.plant.gardenId) case final space?)
                      space.name,
                  ].join(' · '),
                  subtitleUrgent: task.isOverdue,
                  trailing: TaskCheck(task: task),
                  onTap: () => _open(task),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ahead(List<CareTask> tasks) {
    final shown = _showAllAhead ? tasks : tasks.take(_aheadShown).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader('Next 7 days'),
          RowCard(
            children: [
              for (final task in shown)
                AppRow(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  leading: IconTile(task.kind.icon),
                  title: '${task.kind.label} ${task.plant.name}',
                  subtitle: task.kind.dueText(task.plant),
                  onTap: () => _open(task),
                ),
              if (tasks.length > _aheadShown)
                TextButton(
                  onPressed:
                      () => setState(() => _showAllAhead = !_showAllAhead),
                  child: Text(
                    _showAllAhead ? 'Show less' : 'Show all ${tasks.length}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _done(List<DoneTask> done) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader('Done today · ${done.length}'),
          AppCard(
            flat: true,
            bordered: true,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final d in done)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Icon(Icons.check_rounded, size: 17, color: p.fern),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${d.kind.pastTense} '
                            '${_store.plant(d.plantId)!.name}',
                            style: TextStyle(fontSize: 14, color: p.inkSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_store.loaded) return const CareListSkeleton();
    if (_store.failed) {
      return AppErrorView(
        message:
            'Your plants could not be loaded. Check your connection and try '
            'again.',
        onRetry: _store.load,
      );
    }
    if (_store.plants.isEmpty) {
      return EmptyState(
        icon: Icons.local_florist_outlined,
        title: 'Add your first plant',
        message:
            "Thicket works out when it needs water and food, and it'll show "
            'up here on the day.',
        actionLabel: 'Add a plant',
        onAction: () => MainShell.of(context)?.addPlant(),
      );
    }

    final tasks = _store.tasks;
    final due = tasks.where((t) => t.isDue).toList();
    final ahead =
        tasks.where((t) => !t.isDue && t.dueIn <= _daysAhead).toList();
    final done = _store.doneToday;

    return RefreshIndicator.adaptive(
      onRefresh: _store.load,
      child: ListView(
        // Only so it can be pulled to refresh when the list is short; the
        // content itself stays put.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.screen, 8, Gap.screen, 28),
        children: [
          _summary(due.length, done.length),
          for (final kind in CareKind.values)
            if (due.where((t) => t.kind == kind).toList() case final some
                when some.isNotEmpty)
              _dueGroup(kind, some),
          if (ahead.isNotEmpty) _ahead(ahead),
          if (done.isNotEmpty) _done(done),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const TopBar(
        title: 'Today',
        actions: [WeatherAppBarChip(), AccountButton()],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _body(),
      ),
    );
  }
}
