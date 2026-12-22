import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';
import 'sound_prefs.dart';
import 'util.dart';

final reminders = ReminderService();

/// Schedules habit alerts on the phone itself (no internet needed):
///  - "time" reminders ring like an alarm every day (e.g. sleep at 11 PM)
///  - "interval" reminders alert through the day (e.g. drink water every 30 min)
class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;
  bool _asked = false;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _a =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    if (!_android) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    }
    await SoundPrefs.load();
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    final a = _a;
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      'habit_alarm',
      'Habit alarms',
      description: 'Rings like an alarm at the time you choose, e.g. bedtime',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
    await a?.createNotificationChannel(const AndroidNotificationChannel(
      'habit_reminders',
      'Habit reminders',
      description: 'Gentle alerts through the day, e.g. drink water',
      importance: Importance.high,
    ));
  }

  /// Asks for the notification permission (Android 13+). True if allowed.
  Future<bool> askPermission() async {
    await init();
    if (!_android) return false;
    return await _a?.requestNotificationsPermission() ?? true;
  }

  Future<bool> notificationsAllowed() async {
    await init();
    if (!_android) return false;
    return await _a?.areNotificationsEnabled() ?? true;
  }

  Future<bool> exactAllowed() async {
    await init();
    if (!_android) return false;
    return await _a?.canScheduleExactNotifications() ?? false;
  }

  Future<void> askExact() async {
    await init();
    await _a?.requestExactAlarmsPermission();
  }

  int _hash(String s) {
    var h = 7;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }

  tz.TZDateTime _next(int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (!d.isAfter(now)) d = d.add(const Duration(days: 1));
    return d;
  }

  /// One notification channel per (kind, sound). Android locks a channel's sound once it exists,
  /// so picking a new sound simply uses a new channel.
  Future<NotificationDetails> _detailsFor(SoundCat cat) async {
    final key = SoundPrefs.get(cat);
    final silent = key == 'silent';
    final sound = soundFor(key);
    final alarm = cat == SoundCat.alarm;
    final id = 'habito_${cat.name}_$key';
    final name = switch (cat) {
      SoundCat.alarm => 'Alarms (${soundLabel(key)})',
      SoundCat.reminder => 'Habit reminders (${soundLabel(key)})',
      SoundCat.chat => 'Chat messages (${soundLabel(key)})',
    };
    await _a?.createNotificationChannel(AndroidNotificationChannel(
      id,
      name,
      description: alarm ? 'Rings like an alarm at the time you choose' : 'Habito alerts',
      importance: alarm ? Importance.max : Importance.high,
      playSound: !silent,
      sound: sound,
      enableVibration: true,
      audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
    ));
    return NotificationDetails(
      android: AndroidNotificationDetails(
        id,
        name,
        channelDescription: alarm ? 'Rings like an alarm at the time you choose' : 'Habito alerts',
        importance: alarm ? Importance.max : Importance.high,
        priority: Priority.high,
        category: alarm ? AndroidNotificationCategory.alarm : null,
        audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        playSound: !silent,
        sound: sound,
        enableVibration: true,
      ),
    );
  }

  /// Cancels everything and schedules reminders for the habits on today's list.
  /// Your own habits repeat every day; today's mood habits ring today only.
  Future<void> sync(List<Map<String, dynamic>> habits) async {
    try {
      await init();
      if (!_android) return;
      await _plugin.cancelAll();
      final wanted = habits.where((h) => h['remind_on'] == true).toList();
      if (wanted.isEmpty) return;
      if (!await notificationsAllowed()) {
        if (_asked) return;
        _asked = true;
        await askPermission();
        if (!await notificationsAllowed()) return;
      }
      final remindDetails = await _detailsFor(SoundCat.reminder);
      final alarmDetails = await _detailsFor(SoundCat.alarm);
      final exact = await exactAllowed();
      final mode = exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;

      for (final h in wanted) {
        final plan = ReminderPlan.fromRow(h);
        final title = '${h['title']}';
        final oneDay = '${h['kind']}' == 'mood'; // mood habits are only for today
        final base = (_hash('${h['id']}') % 20000) * 40;
        final times = <(int, int)>[];
        if (plan.type == 'time') {
          times.add((plan.hour, plan.minute));
        } else {
          var m = plan.fromH * 60 + plan.fromM;
          final end = plan.toH * 60 + plan.toM;
          while (m <= end && times.length < 36 && plan.everyMin > 0) {
            times.add((m ~/ 60, m % 60));
            m += plan.everyMin;
          }
        }
        final alarm = plan.type == 'time';
        for (var i = 0; i < times.length; i++) {
          final when = _next(times[i].$1, times[i].$2);
          if (oneDay && when.day != tz.TZDateTime.now(tz.local).day) continue; // already passed today
          await _plugin.zonedSchedule(
            id: base + i,
            title: alarm ? '⏰ $title' : title,
            body: alarm ? "It's time for ${title.toLowerCase()}" : 'Time for a quick check-in. Tap to open Habito.',
            scheduledDate: when,
            notificationDetails: alarm ? alarmDetails : remindDetails,
            androidScheduleMode: alarm ? mode : AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: oneDay ? null : DateTimeComponents.time,
          );
        }
      }
    } catch (e) {
      debugPrint('reminders.sync failed: ${errText(e)}');
    }
  }

  /// Shows a test alert right now so the user can check sound and permission.
  Future<void> test({bool alarm = false}) async {
    await init();
    await _plugin.show(
      id: 999999,
      title: alarm ? '⏰ Habito alarm test' : 'Habito reminder test',
      body: alarm ? 'This is how your bedtime alarm will ring.' : 'This is how your water reminders will look.',
      notificationDetails: await _detailsFor(alarm ? SoundCat.alarm : SoundCat.reminder),
    );
  }

  /// Plays the sound the user just picked, as a real notification.
  Future<void> preview(SoundCat cat) async {
    await init();
    if (!_android) return;
    await _plugin.show(
      id: 999998,
      title: switch (cat) {
        SoundCat.alarm => '⏰ Alarm sound',
        SoundCat.reminder => '💧 Reminder sound',
        SoundCat.chat => '💬 Chat sound',
      },
      body: 'This is how it will sound.',
      notificationDetails: await _detailsFor(cat),
    );
  }

  /// A new chat message (used by chat_notifier.dart).
  Future<void> showChat({required String key, required String title, required String body}) async {
    await init();
    if (!_android) return;
    if (!await notificationsAllowed()) return;
    await _plugin.show(
      id: 2000000 + (_hash(key) % 500000),
      title: title,
      body: body,
      notificationDetails: await _detailsFor(SoundCat.chat),
    );
  }

  /// An app alert that is not a chat message (e.g. "You win the challenge!").
  Future<void> showAlert({required String key, required String title, required String body}) async {
    await init();
    if (!_android) return;
    if (!await notificationsAllowed()) return;
    await _plugin.show(
      id: 2600000 + (_hash(key) % 300000),
      title: title,
      body: body,
      notificationDetails: await _detailsFor(SoundCat.reminder),
    );
  }
}
