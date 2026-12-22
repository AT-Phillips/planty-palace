import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import 'plant_repository.dart';

/// Pushes "what needs care today" data into the shared App Group storage
/// the iOS home screen widget (ios/ThicketWidget) reads from. Any failure
/// here is silent/non-blocking - the widget just shows stale data until the
/// next successful refresh, same defensive posture as every other optional
/// enrichment in this app.
class HomeWidgetService {
  static const _appGroupId = 'group.com.austinphillips.thicket';
  static const _widgetKind = 'ThicketWidget';
  static const _countKey = 'widget_plant_count';
  static const _plantsKey = 'widget_plants_json';

  Future<void> refresh() async {
    try {
      final plants = await PlantRepository().getPlants();

      final due = careTasksFor(plants).where((t) => t.isDue).toList();

      final summary = [
        for (final task in due.take(3))
          {
            'name': task.plant.name,
            'status': '${task.kind.label}: ${task.kind.dueText(task.plant)}',
          },
      ];

      await HomeWidget.setAppGroupId(_appGroupId);
      await HomeWidget.saveWidgetData<int>(_countKey, due.length);
      await HomeWidget.saveWidgetData<String>(_plantsKey, jsonEncode(summary));
      await HomeWidget.updateWidget(iOSName: _widgetKind);
    } catch (_) {
      // Widget just shows stale data until the next successful refresh.
    }
  }
}
