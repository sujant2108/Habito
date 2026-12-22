import 'app_state.dart';
import 'mood.dart';
import 'util.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String fmtDate(DateTime d) => '${d.day} ${_mon[d.month - 1]} ${d.year}';
String fmtShort(DateTime d) => '${d.day} ${_mon[d.month - 1]}';
String fmtDay(DateTime d) => '${_wd[d.weekday - 1]} ${d.day} ${_mon[d.month - 1]}';
String monthName(DateTime d) => '${_monFull[d.month - 1]} ${d.year}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// One calendar day of data.
class DayRow {
  final DateTime date;
  final int total; // habits that were on the list that day
  final int done; // habits ticked that day
  final double sleep, workout, km;
  final int water;
  final bool hasStats;
  final String? mood;
  const DayRow(this.date, this.total, this.done, this.sleep, this.water, this.workout, this.km, this.hasStats, this.mood);

  bool get tracked => total > 0;
  double get pct => total == 0 ? 0 : (done / total * 100).clamp(0, 100).toDouble();
  // same rule as the streak in the app: half of the habits done
  bool get complete => total > 0 && done >= (total / 2).ceil();
}

/// Several days grouped together (1 day, 1 week or ~1 month) so charts stay readable.
class Bucket {
  final String label;
  final DateTime start, end;
  final List<DayRow> days;
  Bucket(this.label, this.start, this.end, this.days);

  Iterable<DayRow> get _tracked => days.where((d) => d.tracked);
  double? get pct => _tracked.isEmpty ? null : _tracked.map((d) => d.pct).reduce((a, b) => a + b) / _tracked.length;
  int get done => _tracked.fold(0, (s, d) => s + d.done);
  double? get sleep {
    final l = days.where((d) => d.sleep > 0).toList();
    return l.isEmpty ? null : l.map((d) => d.sleep).reduce((a, b) => a + b) / l.length;
  }

  double? get water {
    final l = days.where((d) => d.hasStats).toList();
    return l.isEmpty ? null : l.map((d) => d.water).reduce((a, b) => a + b) / l.length;
  }

  double get workout => days.fold(0.0, (s, d) => s + d.workout);
  double get km => days.fold(0.0, (s, d) => s + d.km);
}

class TopHabit {
  final String title, icon;
  final int count;
  const TopHabit(this.title, this.icon, this.count);
}

class ReportData {
  final DateTime from, to;
  final List<DayRow> days;
  final int bucketSize;

  // headline numbers
  int trackedDays = 0, habitsDone = 0, habitsPlanned = 0, perfectDays = 0, activeDays = 0, bestStreak = 0;
  double avgPct = 0;
  double? prevAvgPct;
  int sleepDays = 0, sleepOkDays = 0;
  double avgSleep = 0;
  int waterDays = 0, totalWater = 0;
  double avgWater = 0;
  double workoutHours = 0, km = 0;
  int workoutDays = 0;
  Map<String, int> moodCounts = {};
  String? topMood;
  DayRow? bestDay;
  List<TopHabit> topHabits = [];
  double score = 0;
  List<String> insights = [];

  ReportData(this.from, this.to, this.days, this.bucketSize);

  int get spanDays => to.difference(from).inDays + 1;

  bool get isFullMonth {
    final last = DateTime(from.year, from.month + 1, 0);
    return from.day == 1 && to.year == from.year && to.month == from.month && to.day == last.day;
  }

  String get title => isFullMonth ? 'Monthly Report' : 'Progress Report';
  String get rangeText => isFullMonth ? monthName(from) : '${fmtDate(from)} - ${fmtDate(to)}';

  String get grade => score >= 85 ? 'Excellent' : (score >= 70 ? 'Great' : (score >= 50 ? 'Good' : 'Keep going'));

  List<Bucket> get buckets {
    final out = <Bucket>[];
    for (var i = 0; i < days.length; i += bucketSize) {
      final part = days.sublist(i, (i + bucketSize).clamp(0, days.length));
      final a = part.first.date, b = part.last.date;
      final label = bucketSize == 1 ? '${a.day}' : fmtShort(a);
      out.add(Bucket(label, a, b, part));
    }
    return out;
  }

  bool get hasData => trackedDays > 0;
}

int _bucketFor(int span) => span <= 31 ? 1 : (span <= 217 ? 7 : 30);

Future<List<Map<String, dynamic>>> _paged(dynamic Function(int a, int b) run) async {
  final out = <Map<String, dynamic>>[];
  var a = 0;
  while (a < 30000) {
    final r = (await run(a, a + 999)) as List;
    out.addAll(r.map((e) => Map<String, dynamic>.from(e as Map)));
    if (r.length < 1000) break;
    a += 1000;
  }
  return out;
}

/// Loads everything for [from]..[to] (plus the period just before it, to show a trend)
/// and works out the numbers from the user's own habit logs and daily stats.
Future<ReportData> loadReport(DateTime from, DateTime to) async {
  from = dateOnly(from);
  to = dateOnly(to);
  final span = to.difference(from).inDays + 1;
  final prevFrom = from.subtract(Duration(days: span));
  final fetchFrom = ymd(prevFrom), fetchTo = ymd(to);
  final today = dateOnly(DateTime.now());

  final logs = await _paged((a, b) => sb
      .from('habit_logs')
      .select('habit_id,day')
      .eq('user_id', myId)
      .gte('day', fetchFrom)
      .lte('day', fetchTo)
      .order('day')
      .range(a, b));
  final stats = await _paged((a, b) => sb
      .from('daily_stats')
      .select()
      .eq('user_id', myId)
      .gte('day', fetchFrom)
      .lte('day', fetchTo)
      .order('day')
      .range(a, b));
  var moods = <Map<String, dynamic>>[];
  try {
    moods = await _paged((a, b) => sb
        .from('daily_mood')
        .select('day,mood')
        .eq('user_id', myId)
        .gte('day', fetchFrom)
        .lte('day', fetchTo)
        .order('day')
        .range(a, b));
  } catch (_) {/* before update_2.sql */}

  final doneByDay = <String, int>{};
  final doneByHabit = <String, int>{};
  for (final l in logs) {
    final d = l['day'].toString();
    doneByDay[d] = (doneByDay[d] ?? 0) + 1;
    if (d.compareTo(ymd(from)) >= 0) {
      final h = l['habit_id'].toString();
      doneByHabit[h] = (doneByHabit[h] ?? 0) + 1;
    }
  }
  final statByDay = {for (final s in stats) s['day'].toString(): s};
  final moodByDay = {for (final m in moods) m['day'].toString(): m['mood'].toString()};

  // how many habits were on the list each day
  final habits = app.allHabits;
  String kindOf(Map<String, dynamic> h) => (h['kind'] ?? 'custom').toString();
  DateTime created(Map<String, dynamic> h) {
    final c = DateTime.tryParse('${h['created_at']}');
    return c == null ? DateTime(2000) : dateOnly(c.toLocal());
  }

  int totalOn(DateTime d) {
    final key = ymd(d);
    var mood = 0, custom = 0, starter = 0;
    for (final h in habits) {
      switch (kindOf(h)) {
        case 'mood':
          if (h['for_day']?.toString() == key) mood++;
          break;
        case 'starter':
          if (!created(h).isAfter(d)) starter++;
          break;
        default:
          if (!created(h).isAfter(d)) custom++;
      }
    }
    return (mood > 0 ? mood : starter) + custom;
  }

  DayRow rowFor(DateTime d) {
    final key = ymd(d);
    final st = statByDay[key];
    final future = d.isAfter(today);
    return DayRow(
      d,
      future ? 0 : totalOn(d),
      future ? 0 : (doneByDay[key] ?? 0),
      st == null ? 0 : numD(st['sleep_hours']),
      st == null ? 0 : numI(st['water']),
      st == null ? 0 : numD(st['workout_hours']),
      st == null ? 0 : numD(st['exercise_km']),
      st != null,
      moodByDay[key],
    );
  }

  final days = [for (var i = 0; i < span; i++) rowFor(from.add(Duration(days: i)))];
  final prevDays = [for (var i = 0; i < span; i++) rowFor(prevFrom.add(Duration(days: i)))];
  final r = ReportData(from, to, days, _bucketFor(span));
  _fill(r, prevDays);

  final byId = {for (final h in habits) h['id'].toString(): h};
  final top = doneByHabit.entries.where((e) => byId.containsKey(e.key)).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  r.topHabits = [
    for (final e in top.take(5)) TopHabit('${byId[e.key]!['title']}', '${byId[e.key]!['icon']}', e.value)
  ];
  _insights(r);
  return r;
}

void _fill(ReportData r, List<DayRow> prev) {
  final tr = r.days.where((d) => d.tracked).toList();
  r.trackedDays = tr.length;
  r.habitsDone = tr.fold(0, (s, d) => s + d.done);
  r.habitsPlanned = tr.fold(0, (s, d) => s + d.total);
  r.avgPct = tr.isEmpty ? 0 : tr.map((d) => d.pct).reduce((a, b) => a + b) / tr.length;
  r.perfectDays = tr.where((d) => d.pct >= 100).length;
  r.activeDays = tr.where((d) => d.done > 0).length;

  var run = 0;
  for (final d in r.days) {
    if (d.complete) {
      run++;
      if (run > r.bestStreak) r.bestStreak = run;
    } else if (d.tracked) {
      run = 0;
    }
  }

  final pt = prev.where((d) => d.tracked).toList();
  r.prevAvgPct = pt.isEmpty ? null : pt.map((d) => d.pct).reduce((a, b) => a + b) / pt.length;

  final sl = r.days.where((d) => d.sleep > 0).toList();
  r.sleepDays = sl.length;
  r.avgSleep = sl.isEmpty ? 0 : sl.map((d) => d.sleep).reduce((a, b) => a + b) / sl.length;
  r.sleepOkDays = sl.where((d) => d.sleep >= 7).length;

  final wt = r.days.where((d) => d.hasStats).toList();
  r.waterDays = wt.length;
  r.totalWater = wt.fold(0, (s, d) => s + d.water);
  r.avgWater = wt.isEmpty ? 0 : r.totalWater / wt.length;

  r.workoutHours = r.days.fold(0.0, (s, d) => s + d.workout);
  r.km = r.days.fold(0.0, (s, d) => s + d.km);
  r.workoutDays = r.days.where((d) => d.workout > 0 || d.km > 0).length;

  for (final d in r.days) {
    if (d.mood != null) r.moodCounts[d.mood!] = (r.moodCounts[d.mood!] ?? 0) + 1;
  }
  if (r.moodCounts.isNotEmpty) {
    r.topMood = (r.moodCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  for (final d in tr) {
    if (d.done > 0 && (r.bestDay == null || d.pct >= r.bestDay!.pct)) r.bestDay = d;
  }

  // Score (0-100): 60% habit completion, 15% sleep (vs 8 h), 15% water (vs 8 glasses),
  // 10% workout days. Parts with no data are left out and the rest is re-scaled.
  final parts = <List<double>>[]; // [weight, value 0-100]
  if (tr.isNotEmpty) parts.add([.6, r.avgPct]);
  if (r.sleepDays > 0) parts.add([.15, (r.avgSleep / 8 * 100).clamp(0, 100).toDouble()]);
  if (r.waterDays > 0) parts.add([.15, (r.avgWater / 8 * 100).clamp(0, 100).toDouble()]);
  if (tr.isNotEmpty && r.days.any((d) => d.hasStats)) {
    // being active on about half of the days = full marks
    parts.add([.10, (r.workoutDays / r.trackedDays * 100 * 2).clamp(0, 100).toDouble()]);
  }
  final w = parts.fold(0.0, (s, p) => s + p[0]);
  r.score = w == 0 ? 0 : (parts.fold(0.0, (s, p) => s + p[0] * p[1]) / w);
}

void _insights(ReportData r) {
  final out = <String>[];
  if (!r.hasData) {
    r.insights = ['No habit data in this range yet. Tick a few habits and check back.'];
    return;
  }
  final p = r.avgPct.round();
  if (r.avgPct >= 80) {
    out.add('Strong consistency: you completed $p% of your habits.');
  } else if (r.avgPct >= 50) {
    out.add('Steady progress: you completed $p% of your habits. A few more ticks a day will lift this.');
  } else {
    out.add('You completed $p% of your habits. Try fewer, smaller habits on busy days.');
  }
  if (r.prevAvgPct != null) {
    final d = (r.avgPct - r.prevAvgPct!).round();
    if (d >= 3) {
      out.add('Up $d points compared with the previous ${r.spanDays} days. Keep it going!');
    } else if (d <= -3) {
      out.add('Down ${-d} points compared with the previous ${r.spanDays} days. A fresh start today can turn it around.');
    } else {
      out.add('About the same as the previous ${r.spanDays} days.');
    }
  }
  if (r.perfectDays > 0) {
    out.add('${r.perfectDays} perfect day${r.perfectDays == 1 ? '' : 's'} with every habit done.');
  }
  if (r.bestStreak >= 2) out.add('Your longest run in this range was ${r.bestStreak} days in a row.');
  if (r.bestDay != null) out.add('Best day: ${fmtDay(r.bestDay!.date)} (${r.bestDay!.done}/${r.bestDay!.total} habits).');

  if (r.sleepDays > 0) {
    if (r.avgSleep < 7) {
      out.add('You averaged ${fmtNum(double.parse(r.avgSleep.toStringAsFixed(1)))} h of sleep. Most adults need 7-9 h, so try an earlier bedtime.');
    } else {
      out.add('Good sleep: ${fmtNum(double.parse(r.avgSleep.toStringAsFixed(1)))} h on average, and 7 h or more on ${r.sleepOkDays} of ${r.sleepDays} nights.');
    }
  }
  if (r.waterDays > 0) {
    out.add(r.avgWater < 5
        ? 'Water is low at ${r.avgWater.toStringAsFixed(1)} glasses a day. Aim for 8.'
        : 'You drank ${r.avgWater.toStringAsFixed(1)} glasses of water a day on average.');
  }
  if (r.workoutDays > 0) {
    out.add('You were active on ${r.workoutDays} day${r.workoutDays == 1 ? '' : 's'}'
        '${r.workoutHours > 0 ? ' (${fmtNum(double.parse(r.workoutHours.toStringAsFixed(1)))} h workout)' : ''}.');
  }
  final m = moodByKey(r.topMood);
  if (m != null) {
    out.add('Most often you felt ${m.label.toLowerCase()}'
        '${r.topMood == 'tired' || r.topMood == 'stressed' ? '. Prioritise sleep and small breaks.' : '.'}');
  }
  r.insights = out;
}
