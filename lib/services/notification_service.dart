import 'dart:io';

import 'package:flutter/material.dart' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/plant.dart';
import '../utils/care_kind.dart';
import '../utils/care_task.dart';
import 'notification_preferences.dart';

/// One reminder: [day] days from today.
typedef Reminder = ({int day, String title, String body});

/// Works out the reminders for the next two months: at most one a day,
/// covering everything due by then.
///
/// One a day rather than one per task, because iOS keeps only 64 pending
/// notifications per app and silently drops the rest - which a few dozen
/// plants would exceed. For the first week a day with anything outstanding
/// gets a reminder; after that only days when something new comes due.
List<Reminder> planReminders(Iterable<Plant> plants) {
  final tasks = careTasksFor(plants);
  final reminders = <Reminder>[];
  for (var day = 0; day < 60; day++) {
    final due = tasks.where((t) => t.dueIn <= day).toList();
    if (due.isEmpty) continue;
    if (day > 7 && !due.any((t) => t.dueIn == day)) continue;
    reminders.add((day: day, title: _title(due), body: _body(due, day)));
  }
  return reminders;
}

String _title(List<CareTask> due) {
  if (due.length == 1) {
    return '${due.first.kind.label} ${due.first.plant.name}';
  }
  final plants = {for (final t in due) t.plant.id}.length;
  return plants == 1
      ? '${due.first.plant.name} needs care'
      : '$plants plants need care';
}

String _body(List<CareTask> due, int day) {
  if (due.length == 1) {
    final late = day - due.first.dueIn;
    final when = switch (late) {
      <= 0 => 'Due today.',
      1 => 'Due yesterday.',
      _ => 'Due $late days ago.',
    };
    // Only watering depends on how wet the soil still is.
    return due.first.kind == CareKind.water
        ? '$when Check the soil or the pot first.'
        : when;
  }
  return [
    for (final kind in CareKind.values)
      if (due.where((t) => t.kind == kind).toList() case final some
          when some.isNotEmpty)
        '${kind.label} ${_names(some)}',
  ].join('. ');
}

String _names(List<CareTask> tasks) {
  final names = [for (final t in tasks) t.plant.name];
  if (names.length <= 3) return names.join(', ');
  return '${names.take(2).join(', ')} and ${names.length - 2} more';
}

/// Schedules the daily care reminder on the device.
///
/// flutter_local_notifications has no Windows support, so everything here is
/// a no-op there; that keeps `flutter run -d windows` usable for development.
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// Called when a reminder is tapped while the app is already running.
  VoidCallback? onTapped;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _askedPermission = false;

  List<Plant> _latest = const [];
  bool _syncing = false;
  bool _again = false;

  Future<void> initialize() async {
    if (Platform.isWindows) return;
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Permission is asked for once there is something to be reminded of,
        // not in front of a blank screen on first launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => onTapped?.call(),
    );
    _initialized = true;
  }

  /// Replaces every pending reminder with ones matching [plants] and the
  /// current reminder settings.
  Future<void> sync(List<Plant> plants) async {
    _latest = plants;
    if (Platform.isWindows || !_initialized) return;
    // Ticking off several tasks quickly asks for several syncs. Run one at a
    // time, and once more at the end if anything changed meanwhile.
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        await _replaceAll(_latest);
      } while (_again);
    } catch (e) {
      debugPrint('Failed to schedule reminders: $e');
    } finally {
      _syncing = false;
    }
  }

  /// Re-applies the reminder settings to the plants last synced.
  Future<void> refresh() => sync(_latest);

  Future<void> _replaceAll(List<Plant> plants) async {
    await _plugin.cancelAll();
    if (!NotificationPreferences.instance.enabled.value) return;
    final reminders = planReminders(plants);
    if (reminders.isEmpty) return;
    await _requestPermission();

    final time = NotificationPreferences.instance.reminderTime.value;
    final now = DateTime.now();
    for (final r in reminders) {
      final at = DateTime(
        now.year,
        now.month,
        now.day + r.day,
        time.hour,
        time.minute,
      );
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        r.day,
        r.title,
        r.body,
        // From the phone's own clock. tz.local is UTC unless it is set, which
        // is how a 9:00 reminder used to arrive at 9:00 UTC.
        tz.TZDateTime.from(at, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'care_reminders',
            'Care reminders',
            channelDescription: 'One reminder a day when plants need care',
            color: Color(0xFF1F4A36),
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  /// Whether the phone is holding reminders back. False until the app has
  /// asked, since before that there is nothing to complain about.
  Future<bool> isBlocked() async {
    if (Platform.isWindows || !_initialized || !_askedPermission) return false;
    try {
      final android =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.areNotificationsEnabled();
      final ios =
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.checkPermissions();
      return !(android ?? ios?.isEnabled ?? true);
    } catch (e) {
      debugPrint('Could not check whether notifications are allowed: $e');
      return false;
    }
  }

  Future<void> _requestPermission() async {
    if (_askedPermission) return;
    _askedPermission = true;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }
}
