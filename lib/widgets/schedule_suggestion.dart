import 'package:flutter/material.dart';

import '../models/plant.dart';
import '../services/plant_store.dart';
import '../styles/app_theme.dart';
import '../utils/care_kind.dart';
import 'app_dialogs.dart';

/// Offers to change a schedule to match how often a plant really gets its
/// care. Nothing changes unless it is accepted.
class ScheduleSuggestion extends StatelessWidget {
  final Plant plant;
  final CareKind kind;
  final int days;

  const ScheduleSuggestion({
    super.key,
    required this.plant,
    required this.kind,
    required this.days,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = kind.intervalDays(plant);
    final verb = kind.label.toLowerCase();

    void answer(int? to) {
      PlantStore.instance.answerSuggestion(plant, kind, to);
      showAppSnack(
        context,
        to == null
            ? '${plant.name} stays at ${intervalLabel(now).toLowerCase()}'
            : '${plant.name}: $verb ${intervalLabel(to).toLowerCase()}',
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      decoration: BoxDecoration(
        color: kind.color(p).withValues(alpha: 0.13),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(36),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(36),
          bottomLeft: Radius.circular(8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${plant.name} seems to like its own pace',
            style: AppTheme.plantNameStyle(context, size: 18),
          ),
          const SizedBox(height: 5),
          Text(
            'You usually $verb it about ${intervalLabel(days).toLowerCase()}. '
            'The schedule says ${intervalLabel(now).toLowerCase()}.',
            style: TextStyle(fontSize: 14, height: 1.45, color: p.inkSoft),
          ),
          const SizedBox(height: 4),
          Wrap(
            children: [
              TextButton(
                onPressed: () => answer(days),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(right: 14),
                ),
                child: Text('Change to $days days'),
              ),
              TextButton(
                onPressed: () => answer(null),
                style: TextButton.styleFrom(foregroundColor: p.inkSoft),
                child: Text('Keep $now'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
