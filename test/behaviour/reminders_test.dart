import 'package:flutter_test/flutter_test.dart';
import 'package:planty_palace/models/plant.dart';
import 'package:planty_palace/services/notification_service.dart';

import '../support/fake_repositories.dart';

Plant _plant(int i, {required int ago, required int every}) => Plant(
  id: 'r$i',
  name: 'Plant $i',
  species: 'Ficus lyrata',
  imagePath: '',
  careInstructions: '',
  gardenId: 'g1',
  lastWatered: daysAgo(ago),
  wateringIntervalDays: every,
);

void main() {
  test('nothing scheduled, nothing sent', () {
    expect(planReminders([]), isEmpty);
    expect(planReminders([samplePlants().last]), isEmpty);
  });

  test('comes on the day something is due, not before', () {
    final reminders = planReminders([_plant(1, ago: 2, every: 5)]);
    expect(reminders.first.day, 3);
    expect(reminders.first.title, 'Water Plant 1');
  });

  test('says how late a job is once its day has passed', () {
    final reminders = planReminders([_plant(1, ago: 2, every: 5)]);
    final byDay = {for (final r in reminders) r.day: r.body};
    expect(byDay[3], startsWith('Due today.'));
    expect(byDay[4], startsWith('Due yesterday.'));
    expect(byDay[5], startsWith('Due 2 days ago.'));
  });

  test('forty plants still get one a day, within the iOS limit of 64', () {
    final reminders = planReminders([
      for (var i = 0; i < 40; i++) _plant(i, ago: i % 9, every: 3 + i % 30),
    ]);
    expect(reminders.length, lessThanOrEqualTo(60));
    expect({for (final r in reminders) r.day}.length, reminders.length);
    expect(reminders.first.title, matches(r'^\d+ plants need care$'));
  });
}
