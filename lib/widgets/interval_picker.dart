import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import '../utils/haptics.dart';
import 'app_bottom_sheet.dart';
import 'primitives.dart';

/// The choices offered for each kind of care, in days.
List<int> _optionsFor(CareKind kind) => switch (kind) {
  CareKind.water => [for (var d = 1; d <= 30; d++) d, 45, 60],
  CareKind.feed => const [7, 14, 21, 30, 45, 60, 90, 180],
  CareKind.repot => const [180, 365, 540, 730],
  CareKind.prune => const [14, 30, 60, 90, 180, 365],
};

/// Asks how often [kind] should happen. Returns null if dismissed, otherwise
/// a record holding the days, or null inside it for "Off".
Future<(int?,)?> pickInterval(
  BuildContext context, {
  required CareKind kind,
  required int? current,
}) {
  final options = <int?>[null, ..._optionsFor(kind)];
  // A schedule from the plant library may not be one of the usual choices.
  if (!options.contains(current)) {
    options.add(current);
    options.sort((a, b) => (a ?? 0).compareTo(b ?? 0));
  }
  var index = options.indexOf(current);

  return showAppSheet<(int?,)>(
    context,
    builder:
        (context) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${kind.label} how often?',
                  style: AppTheme.plantNameStyle(context, size: 20),
                ),
                SizedBox(
                  height: 190,
                  child: CupertinoPicker(
                    scrollController: FixedExtentScrollController(
                      initialItem: index,
                    ),
                    itemExtent: 40,
                    onSelectedItemChanged: (i) {
                      Haptics.selection();
                      index = i;
                    },
                    children: [
                      for (final days in options)
                        Center(
                          child: Text(
                            intervalLabel(days),
                            style: Theme.of(
                              context,
                            ).textTheme.bodyLarge?.copyWith(fontSize: 19),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, (options[index],)),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
  );
}

/// Asks for a time of day, on the same wheels. Returns null if dismissed.
Future<TimeOfDay?> pickTime(
  BuildContext context, {
  required String title,
  required TimeOfDay current,
}) async {
  final now = DateTime.now();
  final picked = await _pickDateTime(
    context,
    title: title,
    mode: CupertinoDatePickerMode.time,
    current: DateTime(
      now.year,
      now.month,
      now.day,
      current.hour,
      current.minute,
    ),
  );
  return picked == null ? null : TimeOfDay.fromDateTime(picked);
}

/// Asks for a day from [earliest] up to today. Returns null if dismissed.
Future<DateTime?> pickDate(
  BuildContext context, {
  required String title,
  required DateTime current,
  required DateTime earliest,
}) => _pickDateTime(
  context,
  title: title,
  mode: CupertinoDatePickerMode.date,
  current: current,
  earliest: earliest,
  latest: DateTime.now(),
);

Future<DateTime?> _pickDateTime(
  BuildContext context, {
  required String title,
  required CupertinoDatePickerMode mode,
  required DateTime current,
  DateTime? earliest,
  DateTime? latest,
}) {
  var start = current;
  if (latest != null && start.isAfter(latest)) start = latest;
  if (earliest != null && start.isBefore(earliest)) start = earliest;
  var chosen = start;
  return showAppSheet<DateTime>(
    context,
    builder:
        (context) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: AppTheme.plantNameStyle(context, size: 20)),
                SizedBox(
                  height: 190,
                  child: CupertinoTheme(
                    data: CupertinoThemeData(
                      textTheme: CupertinoTextThemeData(
                        dateTimePickerTextStyle: Theme.of(
                          context,
                        ).textTheme.bodyLarge?.copyWith(fontSize: 20),
                      ),
                    ),
                    child: CupertinoDatePicker(
                      mode: mode,
                      use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                      initialDateTime: start,
                      minimumDate: earliest,
                      maximumDate: latest,
                      onDateTimeChanged: (t) => chosen = t,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, chosen),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
  );
}
