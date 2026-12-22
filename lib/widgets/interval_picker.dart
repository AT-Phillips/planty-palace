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
                            style: TextStyle(
                              fontSize: 18,
                              color: context.palette.ink,
                            ),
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
