import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../models/models.dart';

/// NotificationService mengelola pengingat tugas lokal (30 menit sebelum deadline).
/// Aman dijalankan di Android maupun fallback no-op di Web/unit test.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      tz.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();

      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService.initialize skipped: $e');
    }
  }

  int _notificationIdFor(String taskId) => taskId.hashCode & 0x7FFFFFFF;

  /// Jadwalkan pengingat 30 menit sebelum deadline tugas jika waktunya di masa depan.
  Future<void> scheduleTaskReminder(TaskModel task) async {
    if (!_initialized || kIsWeb) return;
    if (task.isCompleted || task.isDraft) {
      await cancelTaskReminder(task.taskId);
      return;
    }

    final reminderTime = task.warningStartDateTime;
    final now = DateTime.now();
    if (!reminderTime.isAfter(now)) return;

    try {
      final scheduledTz = tz.TZDateTime.from(reminderTime, tz.local);
      const androidDetails = AndroidNotificationDetails(
        'myplan_reminders',
        'Pengingat Tugas MyPlan',
        channelDescription: 'Pengingat 30 menit sebelum batas waktu tugas',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _plugin.zonedSchedule(
        id: _notificationIdFor(task.taskId),
        scheduledDate: scheduledTz,
        notificationDetails: const NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Pengingat: ${task.title}',
        body: 'Batas waktu tinggal 30 menit lagi (${task.categoryName}).',
      );
    } catch (e) {
      debugPrint('NotificationService.scheduleTaskReminder skipped: $e');
    }
  }

  Future<void> cancelTaskReminder(String taskId) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancel(id: _notificationIdFor(taskId));
    } catch (e) {
      debugPrint('NotificationService.cancelTaskReminder skipped: $e');
    }
  }
}
