import 'package:flutter/foundation.dart';
import 'mood.dart';
import 'mood_ai.dart';
import 'reminder_plan.dart';
import 'reminders.dart';
import 'util.dart';

/// Holds the signed-in user's data (profile, habits, today's logs, stats, bands).
class AppState extends ChangeNotifier {
  Map<String, dynamic> profile = {};
  List<Map<String, dynamic>> habits = [];
  Set<String> doneToday = {};
  Map<String, int> dayCount = {}; // 'YYYY-MM-DD' -> habits completed that day
  Map<String, Map<String, dynamic>> stats = {};
  List<Map<String, dynamic>> devices = [];
  List<Map<String, dynamic>> allHabits = []; // every habit row (custom, starter, mood)
  String? mood; // today's mood key, null = not picked yet
  int? age;
  bool moodBusy = false;
  bool lastMoodFromAi = false;
  int unread = 0;
  bool loading = false;
  String? error;

  String get name => (profile['name'] ?? 'Friend').toString();
  String get username => (profile['username'] ?? '').toString();
  String get avatar => (profile['avatar'] ?? '🧸').toString();
  String get goal => (profile['goal'] ?? 'Drink more water').toString();

  int get total => habits.length;
  int get done => doneToday.length;

  Map<String, dynamic> get today => stats[ymd(DateTime.now())] ?? {};
  int get water => numI(today['water']);
  double get sleep => numD(today['sleep_hours']);
  double get workout => numD(today['workout_hours']);
  double get exerciseKm => numD(today['exercise_km']);
  String get exerciseType => (today['exercise_type'] ?? 'Bike').toString();
  Mood? get moodInfo => moodByKey(mood);

  /// Hours of sleep to aim for tonight (mood + age + how short last night was).
  double get sleepGoal => sleepNeed(mood: mood, age: age, lastNight: sleep);

  bool get bandConnected => devices.any((d) => d['connected'] == true);

  /// A day counts toward the streak when at least half of the habits are done.
  int get need => total == 0 ? 1 : (total / 2).ceil();
  bool dayComplete(String day) => (dayCount[day] ?? 0) >= need;

  int get streak {
    var d = DateTime.now();
    if (!dayComplete(ymd(d))) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (dayComplete(ymd(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      final id = myId;
      final now = DateTime.now();
      final t = ymd(now);

      final p = await sb.from('profiles').select().eq('id', id).maybeSingle();
      profile = p == null ? {} : Map<String, dynamic>.from(p);

      // mood + age are loaded on their own so the app still works before update_2.sql
      try {
        final m = await sb.from('daily_mood').select('mood').eq('user_id', id).eq('day', t).maybeSingle();
        mood = m == null ? null : m['mood'].toString();
      } catch (_) {
        mood = null;
      }
      try {
        final pp = await sb.from('profile_private').select('age').eq('id', id).maybeSingle();
        age = pp == null ? null : (pp['age'] as num?)?.toInt();
      } catch (_) {
        age = null;
      }

      allHabits = List<Map<String, dynamic>>.from(
          await sb.from('habits').select().eq('user_id', id).order('created_at'));
      habits = _visibleHabits(t);

      final logs = await sb
          .from('habit_logs')
          .select('habit_id,day')
          .eq('user_id', id)
          .gte('day', ymd(now.subtract(const Duration(days: 60))));
      dayCount = {};
      doneToday = {};
      for (final l in logs) {
        final d = l['day'].toString();
        dayCount[d] = (dayCount[d] ?? 0) + 1;
        if (d == t) doneToday.add(l['habit_id'].toString());
      }

      final st = await sb
          .from('daily_stats')
          .select()
          .eq('user_id', id)
          .gte('day', ymd(now.subtract(const Duration(days: 7))));
      stats = {for (final s in st) s['day'].toString(): Map<String, dynamic>.from(s)};

      devices = List<Map<String, dynamic>>.from(
          await sb.from('devices').select().eq('user_id', id));
      error = null;
    } catch (e) {
      error = errText(e);
    }
    await refreshUnread();
    loading = false;
    notifyListeners();
    reminders.sync(habits); // phone alerts for today's habits that have a reminder
  }

  String _kind(Map<String, dynamic> h) => (h['kind'] ?? 'custom').toString();

  /// What the Home screen lists today:
  ///  - before a mood is picked: starter habits + your own habits
  ///  - after: today's mood habits first, then your own habits
  List<Map<String, dynamic>> _visibleHabits(String t) {
    final hasMoodToday =
        mood != null || allHabits.any((h) => _kind(h) == 'mood' && h['for_day']?.toString() == t);
    final list = allHabits.where((h) {
      switch (_kind(h)) {
        case 'mood':
          return h['for_day']?.toString() == t;
        case 'starter':
          return !hasMoodToday;
        default:
          return true;
      }
    }).toList();
    list.sort((a, b) {
      final ka = _kind(a) == 'mood' ? 0 : 1, kb = _kind(b) == 'mood' ? 0 : 1;
      if (ka != kb) return ka - kb;
      return numI(a['pos']) - numI(b['pos']);
    });
    return list;
  }

  /// Saves today's mood and builds today's habits (Gemini, or the built-in list).
  /// Returns null on success, otherwise an error message.
  Future<String?> setMood(String key) async {
    if (moodBusy) return 'Please wait a moment';
    if (mood != null) return 'Your mood is already saved for today';
    moodBusy = true;
    notifyListeners();
    try {
      final t = ymd(DateTime.now());
      final mine = allHabits.where((h) => _kind(h) == 'custom').toList();
      // keep the day to about 7 habits in total
      final count = (7 - mine.length).clamp(3, 7).toInt();
      final res = await generateMoodHabits(
        mood: key,
        count: count,
        avoid: [for (final h in mine) '${h['title']}'],
        goal: goal,
      );
      lastMoodFromAi = res.fromAi;

      await sb.from('habits').delete().eq('user_id', myId).eq('kind', 'mood').eq('for_day', t);
      await sb.from('habits').insert([
        for (var i = 0; i < res.habits.length; i++)
          {
            'user_id': myId,
            'title': res.habits[i]['title'],
            'subtitle': res.habits[i]['subtitle'],
            'icon': res.habits[i]['icon'],
            'kind': 'mood',
            'for_day': t,
            'pos': i,
            // e.g. "Sleep early / Before 11 PM" gets an alarm, "Drink water" gets alerts
            ...ReminderPlan.guess('${res.habits[i]['title']}', '${res.habits[i]['subtitle']}').toRow(),
          }
      ]);
      await sb.from('daily_mood').insert({
        'user_id': myId,
        'day': t,
        'mood': key,
        'sleep_need': sleepNeed(mood: key, age: age, lastNight: sleep),
      });
      moodBusy = false;
      await load();
      return null;
    } catch (e) {
      moodBusy = false;
      notifyListeners();
      return errText(e);
    }
  }

  /// Number of unread notifications (kept separate so the app still works
  /// before update_1.sql has been run).
  Future<void> refreshUnread() async {
    try {
      final r = await sb.from('notifications').select('id').eq('user_id', myId).eq('read', false);
      unread = (r as List).length;
    } catch (_) {
      unread = 0;
    }
    notifyListeners();
  }

  Future<void> toggleHabit(String id) async {
    final t = ymd(DateTime.now());
    final wasDone = doneToday.contains(id);
    if (wasDone) {
      doneToday.remove(id);
      dayCount[t] = (dayCount[t] ?? 1) - 1;
    } else {
      doneToday.add(id);
      dayCount[t] = (dayCount[t] ?? 0) + 1;
    }
    notifyListeners();
    try {
      if (wasDone) {
        await sb.from('habit_logs').delete().eq('habit_id', id).eq('day', t);
      } else {
        await sb.from('habit_logs').insert({'habit_id': id, 'user_id': myId, 'day': t});
        refreshUnread();
      }
    } catch (e) {
      error = errText(e);
      await load();
    }
  }

  Future<void> addHabit(String title, String subtitle, String icon, {ReminderPlan? plan}) async {
    try {
      await sb.from('habits').insert({
        'user_id': myId,
        'title': title,
        'subtitle': subtitle,
        'icon': icon,
        ...(plan ?? ReminderPlan.guess(title, subtitle)).toRow(),
      });
    } catch (e) {
      error = errText(e);
    }
    await load();
  }

  Future<void> deleteHabit(String id) async {
    try {
      await sb.from('habits').delete().eq('id', id);
    } catch (e) {
      error = errText(e);
    }
    await load();
  }

  Future<void> setHabitReminder(String habitId, ReminderPlan plan) async {
    try {
      await sb.from('habits').update(plan.toRow()).eq('id', habitId);
    } catch (e) {
      error = errText(e);
    }
    await load();
  }

  /// Save today's stats (water, sleep_hours, workout_hours, exercise_km, ...)
  Future<void> setStat(Map<String, dynamic> fields) async {
    final t = ymd(DateTime.now());
    stats[t] = {...today, ...fields};
    notifyListeners();
    try {
      await sb.from('daily_stats').upsert({'user_id': myId, 'day': t, ...fields});
    } catch (e) {
      error = errText(e);
      await load();
    }
  }

  Future<void> addWater(int delta) =>
      setStat({'water': (water + delta).clamp(0, 20).toInt()});

  Future<void> setDevice(String name, bool connected) async {
    try {
      await sb
          .from('devices')
          .upsert({'user_id': myId, 'name': name, 'connected': connected});
      final i = devices.indexWhere((d) => d['name'] == name);
      if (i >= 0) {
        devices[i] = {...devices[i], 'connected': connected};
      } else {
        devices.add({'name': name, 'connected': connected});
      }
      notifyListeners();
    } catch (e) {
      error = errText(e);
      notifyListeners();
    }
  }

  void reset() {
    profile = {};
    habits = [];
    allHabits = [];
    mood = null;
    age = null;
    doneToday = {};
    dayCount = {};
    stats = {};
    devices = [];
    unread = 0;
    error = null;
    notifyListeners();
  }
}

final app = AppState();
