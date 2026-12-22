import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What kind of alert: water / habit reminders, bedtime-style alarms, or chat messages.
enum SoundCat { reminder, alarm, chat }

class SoundOption {
  final String key;
  final String label;
  final String emoji;
  const SoundOption(this.key, this.label, this.emoji);
}

/// The 5 custom ones are the .wav files in android/app/src/main/res/raw.
const soundOptions = <SoundOption>[
  SoundOption('drop', 'Water drop', '💧'),
  SoundOption('chime', 'Chime', '🎐'),
  SoundOption('bell', 'Soft bell', '🔔'),
  SoundOption('ping', 'Ping', '✨'),
  SoundOption('beeps', 'Beeps (alarm style)', '⏰'),
  SoundOption('default', 'Phone default', '📱'),
  SoundOption('sys_alarm', 'Phone alarm tone', '⏰'),
  SoundOption('sys_ring', 'Phone ringtone', '📞'),
  SoundOption('silent', 'Silent (vibrate only)', '🔕'),
];

String soundLabel(String key) => soundOptions.firstWhere((o) => o.key == key, orElse: () => soundOptions.first).label;

AndroidNotificationSound? soundFor(String key) {
  switch (key) {
    case 'default':
    case 'silent':
      return null;
    case 'sys_alarm':
      return const UriAndroidNotificationSound('content://settings/system/alarm_alert');
    case 'sys_ring':
      return const UriAndroidNotificationSound('content://settings/system/ringtone');
    default:
      return RawResourceAndroidNotificationSound(key);
  }
}

/// The sound the user picked for each kind of alert (saved on the phone).
class SoundPrefs {
  static final Map<SoundCat, String> _v = {
    SoundCat.reminder: 'drop',
    SoundCat.alarm: 'beeps',
    SoundCat.chat: 'ping',
  };
  static bool chatAlerts = true;
  static bool _loaded = false;

  /// Chats the user muted: 'u:<friendId>' or 'g:<groupId>' (saved on the phone).
  static final Set<String> _muted = {};
  static bool isMuted(String chatKey) => _muted.contains(chatKey);

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      for (final c in SoundCat.values) {
        final s = p.getString('snd_${c.name}');
        if (s != null && soundOptions.any((o) => o.key == s)) _v[c] = s;
      }
      chatAlerts = p.getBool('chat_alerts') ?? true;
      _muted
        ..clear()
        ..addAll(p.getStringList('muted_chats') ?? const []);
    } catch (_) {}
    _loaded = true;
  }

  static String get(SoundCat c) => _v[c]!;

  static Future<void> set(SoundCat c, String key) async {
    _v[c] = key;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('snd_${c.name}', key);
    } catch (_) {}
  }

  static Future<void> setChatAlerts(bool on) async {
    chatAlerts = on;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('chat_alerts', on);
    } catch (_) {}
  }

  /// Mute / unmute one chat. Returns true when the chat is now muted.
  static Future<bool> toggleMute(String chatKey) async {
    final nowMuted = !_muted.contains(chatKey);
    if (nowMuted) {
      _muted.add(chatKey);
    } else {
      _muted.remove(chatKey);
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('muted_chats', _muted.toList());
    } catch (_) {}
    return nowMuted;
  }
}
