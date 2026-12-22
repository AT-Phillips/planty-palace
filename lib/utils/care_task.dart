import '../models/plant.dart';
import 'care_kind.dart';

/// One thing to do: a kind of care, for one plant. A plant that needs both
/// water and food is two tasks, so each can be ticked off on its own.
class CareTask {
  final Plant plant;
  final CareKind kind;

  /// Negative when overdue, 0 today.
  final int dueIn;

  const CareTask(this.plant, this.kind, this.dueIn);

  bool get isDue => dueIn <= 0;
  bool get isOverdue => dueIn < 0;
}

/// Every scheduled task across [plants], most urgent first.
List<CareTask> careTasksFor(Iterable<Plant> plants) {
  final tasks = [
    for (final plant in plants)
      for (final kind in CareKind.values)
        if (kind.dueInDays(plant) case final days?) CareTask(plant, kind, days),
  ];
  tasks.sort((a, b) {
    final byDue = a.dueIn.compareTo(b.dueIn);
    if (byDue != 0) return byDue;
    return a.plant.name.toLowerCase().compareTo(b.plant.name.toLowerCase());
  });
  return tasks;
}
