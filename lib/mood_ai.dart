import 'mood.dart';
import 'util.dart';

class MoodHabitsResult {
  final List<Map<String, String>> habits;
  final bool fromAi;
  const MoodHabitsResult(this.habits, this.fromAi);
}

/// Asks Gemini (through the Supabase Edge Function "mood-habits", so the API key
/// never sits inside the app). If that fails, the built-in list is used.
Future<MoodHabitsResult> generateMoodHabits({
  required String mood,
  required int count,
  required List<String> avoid,
  String goal = '',
}) async {
  final taken = {for (final a in avoid) a.trim().toLowerCase()};
  final out = <Map<String, String>>[];

  void add(String? title, String? sub, String? icon) {
    final ti = (title ?? '').trim();
    if (ti.isEmpty || ti.length > 40) return;
    if (taken.contains(ti.toLowerCase())) return;
    taken.add(ti.toLowerCase());
    var ic = (icon ?? '').trim();
    if (ic.isEmpty || ic.length > 8) ic = '✅';
    var su = (sub ?? '').trim();
    if (su.length > 40) su = su.substring(0, 40);
    out.add({'title': ti, 'subtitle': su, 'icon': ic});
  }

  var fromAi = false;
  try {
    final res = await sb.functions
        .invoke('mood-habits', body: {'mood': mood, 'count': count, 'avoid': avoid, 'goal': goal})
        .timeout(const Duration(seconds: 25));
    final data = res.data;
    if (data is Map && data['habits'] is List) {
      for (final h in data['habits'] as List) {
        if (h is Map) add('${h['title']}', '${h['subtitle'] ?? ''}', '${h['icon'] ?? ''}');
        if (out.length >= count) break;
      }
      fromAi = out.isNotEmpty;
    }
  } catch (_) {
    // not deployed / no key / offline -> fall back below
  }

  // top up from the built-in list so the day always has enough habits
  final pool = List<List<String>>.from(kFallbackHabits[mood] ?? kFallbackHabits['calm']!)..shuffle();
  for (final p in pool) {
    if (out.length >= count) break;
    add(p[0], p[1], p[2]);
  }
  return MoodHabitsResult(out.take(count).toList(), fromAi);
}
