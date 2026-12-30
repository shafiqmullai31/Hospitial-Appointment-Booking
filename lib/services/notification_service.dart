import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';

/// On-device reminders only. Server-triggered push needs a trusted backend.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }

  /// Rebuilds reminders (2 hours before) from the patient's confirmed appointments.
  Future<void> syncReminders(List<Appointment> appointments) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    for (final a in appointments.where((a) => a.status == AppointmentStatus.confirmed)) {
      final when = a.startAt.subtract(const Duration(hours: 2));
      if (when.isBefore(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: a.id.hashCode & 0x7fffffff,
        title: 'Appointment reminder',
        body: '${a.doctorName} at ${a.branchName}, ${a.whenLabel}',
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('appointments', 'Appointment reminders'),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
