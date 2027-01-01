import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/study_models.dart';

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  static const String _prefReminderDays = 'reminder_days_before';
  static const String _prefEnabled = 'notifications_enabled';
  static const String _channelId = 'study_tracker_reminders';
  static const String _channelName = 'Study Tracker Reminders';
  static const String _channelDesc =
      'Offline alerts for upcoming assignments, tasks, and focus sessions.';

  static const int _focusDoneId = 900001;
  static const int _testNotificationId = 900002;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.UTC);

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {
      // Keep app working even if notification init is unavailable.
    }
  }

  Future<bool> requestPermission() async {
    await init();
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidPlugin?.requestNotificationsPermission();
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<int> getReminderDays() async {
    final prefs = await SharedPreferences.getInstance();
    final days = prefs.getInt(_prefReminderDays) ?? 3;
    if (days < 1) return 1;
    if (days > 5) return 5;
    return days;
  }

  Future<void> setReminderDays(int days) async {
    final safeDays = days < 1 ? 1 : (days > 5 ? 5 : days);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefReminderDays, safeDays);
  }

  Future<bool> areNotificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefEnabled) ?? true;
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabled, enabled);
  }

  NotificationDetails _buildDetails() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
    );
    return const NotificationDetails(android: androidDetails);
  }

  DateTime? _parseIsoDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }

  Future<void> cancelTaskReminders(int taskId) async {
    await init();
    try {
      await _plugin.cancel(taskId * 2);
      await _plugin.cancel(taskId * 2 + 1);
    } catch (_) {
      // Ignore cancel errors safely.
    }
  }

  Future<void> scheduleTaskReminders(
    TaskItem task, {
    int? reminderDaysOverride,
  }) async {
    final taskId = task.id;
    if (taskId == null) return;

    await init();
    await cancelTaskReminders(taskId);

    final enabled = await areNotificationsEnabled();
    if (!enabled || task.status == 'done') return;

    final dueDate = _parseIsoDate(task.date);
    if (dueDate == null) return;

    final daysBefore = reminderDaysOverride ?? await getReminderDays();
    final now = DateTime.now();
    final details = _buildDetails();
    final kindLabel = task.type == 'assignment' ? 'Assignment' : 'Task';
    final dueText = DateFormat('EEE, d MMM').format(dueDate);
    final subjectText = (task.subjectCode != null &&
            task.subjectCode!.trim().isNotEmpty)
        ? ' (${task.subjectCode!.trim()})'
        : '';

    // 1. Advance reminder (e.g., 3-5 days before at 9:00 AM local time)
    final advanceLocal = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day - daysBefore,
      9,
      0,
    );
    if (advanceLocal.isAfter(now)) {
      try {
        final advanceUtc = tz.TZDateTime.from(advanceLocal.toUtc(), tz.UTC);
        await _plugin.zonedSchedule(
          taskId * 2,
          'Upcoming $kindLabel in $daysBefore day${daysBefore == 1 ? '' : 's'}',
          '${task.title}$subjectText is due on $dueText.',
          advanceUtc,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        // Ignore if scheduling is blocked by OS settings.
      }
    }

    // 2. Due-day morning reminder (8:00 AM local time)
    final dueMorningLocal = DateTime(
      dueDate.year,
      dueDate.month,
      dueDate.day,
      8,
      0,
    );
    if (dueMorningLocal.isAfter(now)) {
      try {
        final dueMorningUtc =
            tz.TZDateTime.from(dueMorningLocal.toUtc(), tz.UTC);
        await _plugin.zonedSchedule(
          taskId * 2 + 1,
          '$kindLabel Due Today',
          '${task.title}$subjectText is due today ($dueText).',
          dueMorningUtc,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        // Ignore if scheduling is blocked by OS settings.
      }
    }
  }

  Future<void> rescheduleAllTasks(List<TaskItem> tasks) async {
    final daysBefore = await getReminderDays();
    final enabled = await areNotificationsEnabled();
    for (final task in tasks) {
      final id = task.id;
      if (id == null) continue;
      if (!enabled || task.status == 'done') {
        await cancelTaskReminders(id);
      } else {
        await scheduleTaskReminders(task, reminderDaysOverride: daysBefore);
      }
    }
  }

  Future<void> showFocusCompleteNotification(int minutes) async {
    final enabled = await areNotificationsEnabled();
    if (!enabled) return;
    await init();
    try {
      await _plugin.show(
        _focusDoneId,
        'Focus Session Complete!',
        'Awesome work! You completed a $minutes-minute study session.',
        _buildDetails(),
      );
    } catch (_) {
      // Ignore safely.
    }
  }

  Future<void> showTestNotification() async {
    await init();
    await requestPermission();
    try {
      await _plugin.show(
        _testNotificationId,
        'Study Tracker Reminder',
        'Offline reminders are working on your phone!',
        _buildDetails(),
      );
    } catch (_) {
      // Ignore safely.
    }
  }
}
