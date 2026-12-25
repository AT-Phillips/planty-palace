import 'package:flutter/material.dart';

import '../models/plant.dart';
import '../styles/palette.dart';
import '../styles/thicket_icons.dart';

/// The four care schedules a plant can have, and everything the app needs to
/// know about each: wording, icon, and how its dates are worked out.
enum CareKind { water, feed, repot, prune }

/// Whole days from today to [date], ignoring the time of day. Compared in UTC
/// so a daylight-saving change can't make a day 23 hours long and vanish.
int daysFromToday(DateTime date) {
  final now = DateTime.now();
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

String pluralDays(int n) => '$n day${n == 1 ? '' : 's'}';

extension CareKindInfo on CareKind {
  /// "Water", "Feed", ...
  String get label => switch (this) {
    CareKind.water => 'Water',
    CareKind.feed => 'Feed',
    CareKind.repot => 'Repot',
    CareKind.prune => 'Prune',
  };

  /// "Watered", "Fed", ...
  String get pastTense => switch (this) {
    CareKind.water => 'Watered',
    CareKind.feed => 'Fed',
    CareKind.repot => 'Repotted',
    CareKind.prune => 'Pruned',
  };

  IconData get icon => switch (this) {
    CareKind.water => ThicketIcons.water,
    CareKind.feed => ThicketIcons.feed,
    CareKind.repot => ThicketIcons.repot,
    CareKind.prune => ThicketIcons.prune,
  };

  Color color(Palette p) => switch (this) {
    CareKind.water => p.water,
    CareKind.feed => p.feed,
    CareKind.repot => p.repot,
    CareKind.prune => p.prune,
  };

  /// How to tell whether the plant really needs it, and how to do it.
  String get howTo => switch (this) {
    CareKind.water =>
      'Push a finger an inch into the soil. If it feels dry, water until it '
          'runs out of the bottom, then empty the saucer. If it is still '
          'damp, wait.',
    CareKind.feed =>
      'Use houseplant fertilizer at the strength on the label, on soil that '
          'is already damp. Skip feeding in winter, when growth slows.',
    CareKind.repot =>
      'Look for roots circling the pot or growing out of the holes. If you '
          'see them, move up one pot size, 1 to 2 inches wider.',
    CareKind.prune =>
      'Snip off dead, yellow or leggy growth just above a leaf joint, with '
          'clean scissors. Never take more than a third at once.',
  };

  /// The care-log `type` string this kind is stored as.
  String get logType => switch (this) {
    CareKind.water => 'watering',
    CareKind.feed => 'fertilizing',
    CareKind.repot => 'repotting',
    CareKind.prune => 'pruning',
  };

  /// The Plant document field holding when this was last done.
  String get lastPerformedField => switch (this) {
    CareKind.water => 'lastWatered',
    CareKind.feed => 'lastFertilized',
    CareKind.repot => 'lastRepotted',
    CareKind.prune => 'lastPruned',
  };

  /// The Plant document field holding how often.
  String get intervalField => switch (this) {
    CareKind.water => 'wateringIntervalDays',
    CareKind.feed => 'fertilizingIntervalDays',
    CareKind.repot => 'repottingIntervalDays',
    CareKind.prune => 'pruningIntervalDays',
  };

  static CareKind fromLogType(String type) => CareKind.values.firstWhere(
    (k) => k.logType == type,
    orElse: () => CareKind.water,
  );

  int? intervalDays(Plant plant) => switch (this) {
    CareKind.water => plant.wateringIntervalDays,
    CareKind.feed => plant.fertilizingIntervalDays,
    CareKind.repot => plant.repottingIntervalDays,
    CareKind.prune => plant.pruningIntervalDays,
  };

  String? lastPerformed(Plant plant) => switch (this) {
    CareKind.water => plant.lastWatered,
    CareKind.feed => plant.lastFertilized,
    CareKind.repot => plant.lastRepotted,
    CareKind.prune => plant.lastPruned,
  };

  bool isScheduled(Plant plant) => intervalDays(plant) != null;

  /// The day this is next due, or null if it isn't scheduled. A schedule with
  /// no recorded "last done" is due today, so it gets looked at.
  DateTime? dueDate(Plant plant) {
    final interval = intervalDays(plant);
    if (interval == null) return null;

    final last = DateTime.tryParse(lastPerformed(plant) ?? '')?.toLocal();
    final now = DateTime.now();
    var due =
        last == null
            ? DateTime(now.year, now.month, now.day)
            : DateTime(last.year, last.month, last.day + interval);

    final snoozed = DateTime.tryParse(plant.snoozes[name] ?? '');
    if (snoozed != null && snoozed.isAfter(due)) due = snoozed;
    return due;
  }

  /// Days until due: negative when overdue, null when unscheduled.
  int? dueInDays(Plant plant) {
    final due = dueDate(plant);
    return due == null ? null : daysFromToday(due);
  }

  /// How much is left before it is due: 1 just after, 0 when it's time.
  double level(Plant plant) {
    final days = dueInDays(plant);
    final interval = intervalDays(plant);
    if (days == null || interval == null || interval == 0) return 0;
    return (days / interval).clamp(0.0, 1.0);
  }

  /// "Today", "In 3 days", "2 days overdue".
  String dueText(Plant plant) {
    final days = dueInDays(plant);
    if (days == null) return 'Not scheduled';
    if (days < 0) return '${pluralDays(-days)} overdue';
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  /// "Last 5 days ago", or null if never recorded.
  String? lastText(Plant plant) {
    final last = DateTime.tryParse(lastPerformed(plant) ?? '')?.toLocal();
    if (last == null) return null;
    final ago = -daysFromToday(last);
    if (ago <= 0) return '$pastTense today';
    if (ago == 1) return '$pastTense yesterday';
    return '$pastTense $ago days ago';
  }

  bool doneToday(Plant plant) {
    final last = DateTime.tryParse(lastPerformed(plant) ?? '')?.toLocal();
    return last != null && daysFromToday(last) == 0;
  }

  /// [Plant.gaps] once this has been done at [at]. Doing it again the same day
  /// says nothing about how often it's needed, so that doesn't count.
  Map<String, List<int>> gapsAfter(Plant plant, DateTime at) {
    final last = DateTime.tryParse(lastPerformed(plant) ?? '')?.toLocal();
    if (last == null) return plant.gaps;
    final gap = daysFromToday(at) - daysFromToday(last);
    if (gap < 1) return plant.gaps;
    final all = [...?plant.gaps[name], gap];
    return {
      ...plant.gaps,
      name: all.length > 6 ? all.sublist(all.length - 6) : all,
    };
  }

  /// How often this really gets done, when that is clearly not what the
  /// schedule says; otherwise null. Needs a few times to go on, and goes by
  /// the middle one, so a holiday or one early watering doesn't count.
  int? suggestInterval(Plant plant) {
    final interval = intervalDays(plant);
    final past = plant.gaps[name];
    if (interval == null || past == null || past.length < 3) return null;
    final recent = past.sublist(past.length > 5 ? past.length - 5 : 0)..sort();
    final usual = recent[recent.length ~/ 2];
    final off = (usual - interval).abs();
    return off >= 2 && off >= interval * 0.2 ? usual : null;
  }

  /// [plant] with this care recorded as done at [at], which also ends any
  /// snooze. The local mirror of what the repository writes.
  Plant withPerformed(Plant plant, DateTime at) {
    final stamp = at.toIso8601String();
    final p = plant.copyWith(
      snoozes: {...plant.snoozes}..remove(name),
      gaps: gapsAfter(plant, at),
    );
    return switch (this) {
      CareKind.water => p.copyWith(lastWatered: stamp),
      CareKind.feed => p.copyWith(lastFertilized: stamp),
      CareKind.repot => p.copyWith(lastRepotted: stamp),
      CareKind.prune => p.copyWith(lastPruned: stamp),
    };
  }
}

/// "Every 7 days", "Every 3 months", "Yearly".
String intervalLabel(int? days) {
  if (days == null) return 'Off';
  if (days == 1) return 'Every day';
  if (days == 365) return 'Yearly';
  if (days == 730) return 'Every 2 years';
  if (days >= 60 && days % 30 == 0) return 'Every ${days ~/ 30} months';
  return 'Every $days days';
}
