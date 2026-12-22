import 'app_state.dart';
import 'mood.dart';
import 'util.dart';

class ChatTurn {
  final bool me;
  final String text;
  const ChatTurn(this.me, this.text);
}

class AiReply {
  final String text;
  final List<Map<String, String>> habits; // proposals only, nothing is added yet
  const AiReply(this.text, this.habits);
}

/// Talks to the Supabase Edge Function "ai-chat" (Gemini key stays on the server).
/// persona: 'friend' or 'trainer'. Throws if the function is missing or fails.
Future<AiReply> askBuddy({required List<ChatTurn> history, required String persona}) async {
  final plan = exerciseGoal(app.mood);
  final context = {
    'name': app.name,
    'goal': app.goal,
    'mood': app.moodInfo?.label,
    'habitsDone': app.done,
    'habitsTotal': app.total,
    'water': app.water,
    'sleepLastNight': app.sleep,
    'sleepGoal': app.sleepGoal,
    'streak': app.streak,
    'exerciseGoal': plan == null ? null : '${plan.type} ${fmtNum(plan.km)} km',
    'habits': app.habits.take(15).map((h) => '${h['title']}').toList(),
  };
  final res = await sb.functions
      .invoke('ai-chat', body: {
        'persona': persona,
        'context': context,
        'messages': [
          for (final m in history.length > 12 ? history.sublist(history.length - 12) : history)
            {'role': m.me ? 'user' : 'model', 'text': m.text},
        ],
      })
      .timeout(const Duration(seconds: 45));
  final data = res.data;
  if (data is! Map || data['reply'] is! String || (data['reply'] as String).trim().isEmpty) {
    throw Exception('Bad reply from AI');
  }
  final taken = {for (final h in app.habits) '${h['title']}'.trim().toLowerCase()};
  final habits = <Map<String, String>>[];
  if (data['habits'] is List) {
    for (final h in data['habits'] as List) {
      if (h is! Map) continue;
      final title = '${h['title'] ?? ''}'.trim();
      if (title.isEmpty || title.length > 40 || taken.contains(title.toLowerCase())) continue;
      taken.add(title.toLowerCase());
      var icon = '${h['icon'] ?? ''}'.trim();
      if (icon.isEmpty || icon.length > 8) icon = '✅';
      var sub = '${h['subtitle'] ?? ''}'.trim();
      if (sub.length > 40) sub = sub.substring(0, 40);
      habits.add({'title': title, 'subtitle': sub, 'icon': icon});
      if (habits.length >= 5) break;
    }
  }
  return AiReply((data['reply'] as String).trim(), habits);
}
