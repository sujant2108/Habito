/// A habit's reminder settings, plus a "smart guess" from the habit's name and
/// timing text (e.g. "Sleep early / Before 11 PM" -> alarm at 11:00 PM,
/// "Drink Water / Every 30 minutes" -> alert every 30 minutes).
class ReminderPlan {
  final bool on;
  final String type; // 'time' = one alarm a day, 'interval' = repeat during the day
  final int hour, minute; // for 'time'
  final int everyMin; // for 'interval'
  final int fromH, fromM, toH, toM; // window for 'interval'

  const ReminderPlan({
    this.on = false,
    this.type = 'time',
    this.hour = 8,
    this.minute = 0,
    this.everyMin = 120,
    this.fromH = 9,
    this.fromM = 0,
    this.toH = 21,
    this.toM = 0,
  });

  ReminderPlan copyWith({
    bool? on,
    String? type,
    int? hour,
    int? minute,
    int? everyMin,
    int? fromH,
    int? fromM,
    int? toH,
    int? toM,
  }) =>
      ReminderPlan(
        on: on ?? this.on,
        type: type ?? this.type,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        everyMin: everyMin ?? this.everyMin,
        fromH: fromH ?? this.fromH,
        fromM: fromM ?? this.fromM,
        toH: toH ?? this.toH,
        toM: toM ?? this.toM,
      );

  static String _hhmm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  /// Columns to save on the habits table.
  Map<String, dynamic> toRow() => {
        'remind_on': on,
        'remind_type': type,
        'remind_time': _hhmm(hour, minute),
        'remind_every': everyMin,
        'remind_from': _hhmm(fromH, fromM),
        'remind_to': _hhmm(toH, toM),
      };

  static (int, int) _parse(dynamic v, int dh, int dm) {
    final s = '${v ?? ''}';
    final p = s.split(':');
    if (p.length < 2) return (dh, dm);
    return (int.tryParse(p[0]) ?? dh, int.tryParse(p[1]) ?? dm);
  }

  factory ReminderPlan.fromRow(Map<String, dynamic> h) {
    final t = _parse(h['remind_time'], 8, 0);
    final f = _parse(h['remind_from'], 9, 0);
    final e = _parse(h['remind_to'], 21, 0);
    return ReminderPlan(
      on: h['remind_on'] == true,
      type: '${h['remind_type'] ?? 'time'}' == 'interval' ? 'interval' : 'time',
      hour: t.$1,
      minute: t.$2,
      everyMin: (h['remind_every'] as num?)?.toInt() ?? 120,
      fromH: f.$1,
      fromM: f.$2,
      toH: e.$1,
      toM: e.$2,
    );
  }

  /// "11:00 PM"
  static String fmt(int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
  }

  String get summary {
    if (!on) return 'Off';
    if (type == 'time') return 'Alarm at ${fmt(hour, minute)}';
    final e = everyMin % 60 == 0 ? '${everyMin ~/ 60} h' : '$everyMin min';
    return 'Every $e, ${fmt(fromH, fromM)} - ${fmt(toH, toM)}';
  }

  /// Number of alerts per day for an interval plan.
  int get slots {
    if (type != 'interval') return 1;
    final a = fromH * 60 + fromM, b = toH * 60 + toM;
    if (b <= a || everyMin <= 0) return 1;
    return ((b - a) ~/ everyMin) + 1;
  }

  /// Guess a plan from the habit's title and its timing text. Returns "off" if nothing fits.
  static ReminderPlan guess(String title, String subtitle) {
    final ti = title.toLowerCase();
    final su = subtitle.toLowerCase();

    // water / hydration -> repeat alert
    if (ti.contains('water') || ti.contains('hydrat')) {
      var every = 120;
      final m = RegExp(r'every\s+(\d+)\s*(min|minute|minutes|h|hr|hrs|hour|hours)').firstMatch(su);
      if (m != null) {
        final n = int.parse(m.group(1)!);
        every = m.group(2)!.startsWith('m') ? n : n * 60;
      }
      every = every.clamp(30, 360).toInt();
      return ReminderPlan(on: true, type: 'interval', everyMin: every);
    }

    // sleep / bedtime -> alarm at the time written in the text ("Before 11 PM")
    if (ti.contains('sleep') || ti.contains('bed')) {
      final m = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(am|pm)').firstMatch(su);
      var h = 23, mi = 0;
      if (m != null) {
        h = int.parse(m.group(1)!) % 12;
        mi = int.tryParse(m.group(2) ?? '0') ?? 0;
        if (m.group(3) == 'pm') h += 12;
      }
      return ReminderPlan(on: true, type: 'time', hour: h, minute: mi);
    }
    return const ReminderPlan();
  }
}
