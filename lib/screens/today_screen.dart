import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/garden.dart';
import '../services/plant_repository.dart';
import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import '../utils/haptics.dart';
import '../widgets/account_button.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/care_task_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/foliage.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/schedule_suggestion.dart';
import '../widgets/section_header.dart';
import '../widgets/shimmer.dart';
import '../widgets/weather_appbar_chip.dart';
import '../widgets/week_ahead.dart';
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
  PlantStore get _store => PlantStore.instance;

  void _open(CareTask task) => showCareTaskSheet(
    context,
    task,
    linkLabel: 'Open plant page',
    onLink: () => MainShell.of(context)?.openPlant(task.plant.id!),
  );

  static String _date() {
    const days = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
      'Sunday',
    ];
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July', //
      'August', 'September', 'October', 'November', 'December',
    ];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  /// The day at a glance, on the canopy.
  Widget _canopy({required int due, required int done}) {
    final p = context.palette;
    final ready = _store.loaded && !_store.failed && _store.plants.isNotEmpty;
    final headline =
        !ready
            ? 'Today'
            : due > 0
            ? '$due thing${due == 1 ? '' : 's'} to do'
            : done > 0
            ? 'All done for today'
            : 'Nothing to do today';

    return CanopyPanel(
      padding: const EdgeInsets.fromLTRB(Gap.screen + 2, 6, 8, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _date(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.onCanopySoft,
                  ),
                ),
              ),
              const WeatherAppBarChip(),
              const AccountButton(),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text(
              headline,
              style: AppTheme.plantNameStyle(
                context,
                size: 33,
              ).copyWith(color: p.onCanopy, height: 1.15, letterSpacing: -0.6),
            ),
          ),
          if (ready && due + done > 0) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 40),
              child: Sprig(done: done, total: due + done, color: p.onCanopy),
            ),
            if (due > 0) ...[
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  done == 0
                      ? 'A leaf for each job. They fill in as you go.'
                      : '$done of ${due + done} done',
                  style: TextStyle(fontSize: 13, color: p.onCanopySoft),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// All the watering together, then all the feeding: how you'd actually walk
  /// round the house with a can.
  Widget _dueGroup(CareKind kind, List<CareTask> tasks) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
            child: SectionHeader(
              kind.label,
              icon: kind.icon,
              color: kind.color(p),
              count: tasks.length,
              padding: const EdgeInsets.only(bottom: 4),
              action:
                  tasks.length > 1
                      ? SectionAction(
                        label: 'Mark all done',
                        icon: null,
                        onPressed: () => completeTasks(context, tasks),
                      )
                      : null,
            ),
          ),
          if (_byRoom(kind, tasks))
            for (final space in _store.spaces)
              ..._room(space, [
                for (final t in tasks)
                  if (t.plant.gardenId == space.id) t,
              ])
          else
            for (final task in tasks) _taskRow(task, showSpace: true),
        ],
      ),
    );
  }

  /// A long list goes room by room, so nobody has to cross the house and back.
  /// Counts what is already done, so the list doesn't rearrange itself as it
  /// gets shorter.
  bool _byRoom(CareKind kind, List<CareTask> tasks) {
    final done = _store.doneToday.where((d) => d.kind == kind);
    if (tasks.length + done.length < 6) return false;
    final rooms = {
      for (final t in tasks) t.plant.gardenId,
      for (final d in done) _store.plant(d.plantId)?.gardenId,
    };
    // A plant whose space can't be found would otherwise go missing.
    return rooms.length > 1 &&
        tasks.every((t) => _store.space(t.plant.gardenId) != null);
  }

  List<Widget> _room(Garden space, List<CareTask> tasks) {
    if (tasks.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 0),
        child: SizedBox(
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    space.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: context.palette.inkSoft,
                    ),
                  ),
                ),
              ),
              if (tasks.length > 1)
                Semantics(
                  label: 'Mark ${space.name} done',
                  excludeSemantics: true,
                  button: true,
                  onTap: () => completeTasks(context, tasks),
                  child: SectionAction(
                    label: 'Mark ${tasks.length} done',
                    icon: null,
                    onPressed: () => completeTasks(context, tasks),
                  ),
                ),
            ],
          ),
        ),
      ),
      for (final task in tasks) _taskRow(task, showSpace: false),
    ];
  }

  Widget _taskRow(CareTask task, {required bool showSpace}) => AppRow(
    key: ValueKey((task.plant.id, task.kind)),
    padding: const EdgeInsets.fromLTRB(Gap.screen, 8, 11, 8),
    leading: PlantThumbnail(plant: task.plant, size: 62),
    title: task.plant.name,
    serifTitle: true,
    titleSize: 18,
    subtitle: [
      task.kind.dueText(task.plant),
      if (showSpace)
        if (_store.space(task.plant.gardenId) case final space?) space.name,
    ].join(' · '),
    subtitleUrgent: task.isOverdue,
    trailing: TaskCheck(task: task),
    onTap: () => _open(task),
  );

  Widget _done(List<DoneTask> done) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 28, Gap.screen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader('Done today', count: done.length),
          for (final d in done) _doneRow(d),
        ],
      ),
    );
  }

  Widget _doneRow(DoneTask done) {
    final p = context.palette;
    final what = '${done.kind.pastTense} ${_store.plant(done.plantId)!.name}';
    final undo = _store.undoFor(done);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Icon(ThicketIcons.check, size: 18, color: done.kind.color(p)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              what,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, color: p.inkSoft),
            ),
          ),
          if (undo != null)
            IconButton(
              tooltip: 'Undo: $what',
              icon: Icon(ThicketIcons.undo, size: 19, color: p.inkSoft),
              onPressed: () {
                Haptics.light();
                // The message that offered the same thing is out of date now.
                ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
                _store.takeBack([undo]);
              },
            ),
        ],
      ),
    );
  }

  Widget _body() {
    final tasks = _store.tasks;
    final due = tasks.where((t) => t.isDue).toList();
    final done = _store.doneToday;
    final canopy = _canopy(due: due.length, done: done.length);

    final instead =
        !_store.loaded
            ? const CareListSkeleton()
            : _store.failed
            ? AppErrorView(
              message:
                  'Your plants could not be loaded. Check your connection and '
                  'try again.',
              onRetry: _store.load,
            )
            : _store.plants.isEmpty
            ? EmptyState(
              icon: ThicketIcons.sprout,
              title: 'Add your first plant',
              message:
                  "Thicket works out when it needs water, and it'll show up "
                  'here on the day.',
              actionLabel: 'Add a plant',
              onAction: () => MainShell.of(context)?.addPlant(),
            )
            : null;
    if (instead != null) {
      return Column(children: [canopy, Expanded(child: instead)]);
    }

    final suggestion = _store.suggestions.firstOrNull;
    return RefreshIndicator.adaptive(
      onRefresh: _store.load,
      // Beside the date, clear of the heading.
      edgeOffset: 2,
      displacement: 0,
      color: context.palette.onCanopy,
      backgroundColor: context.palette.canopyLeaf,
      child: ListView(
        // Only so it can be pulled to refresh when the list is short; the
        // content itself stays put.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          canopy,
          // Shrinks smoothly as jobs are ticked off, rather than jumping.
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final kind in CareKind.values)
                  if (due.where((t) => t.kind == kind).toList() case final some
                      when some.isNotEmpty)
                    _dueGroup(kind, some),
              ],
            ),
          ),
          if (suggestion != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.screen, 26, Gap.screen, 0),
              child: ScheduleSuggestion(
                plant: suggestion.plant,
                kind: suggestion.kind,
                days: suggestion.days,
              ),
            ),
          WeekAhead(tasks: tasks, onOpen: _open),
          if (done.isNotEmpty) _done(done),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            // Behind the clock, so the list never shows through it.
            Container(height: top, color: context.palette.canopy),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: ListenableBuilder(
                  listenable: _store,
                  builder: (context, _) => _body(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
