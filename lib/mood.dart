import 'dart:ui' show Color;

/// Moods the user can pick once a day.
class Mood {
  final String key, label, emoji, sleepWhy;
  final Color color;
  final double sleepDelta; // extra hours of sleep this mood needs
  const Mood(this.key, this.label, this.emoji, this.color, this.sleepDelta, this.sleepWhy);
}

const kMoods = <Mood>[
  Mood('happy', 'Happy', '😄', Color(0xFFFFE08A), 0, 'A steady sleep keeps your good mood going'),
  Mood('calm', 'Calm', '😌', Color(0xFFCFEFDF), 0, 'Keep your routine to stay relaxed'),
  Mood('energetic', 'Energetic', '⚡', Color(0xFFFFD2A8), 0, 'Sleep on time so tomorrow stays strong'),
  Mood('tired', 'Tired', '😴', Color(0xFFD9DDF7), 1, 'Tired days need extra recovery'),
  Mood('stressed', 'Stressed', '😰', Color(0xFFFFD2D9), 0.5, 'Stress is easier to handle after more rest'),
  Mood('sad', 'Sad', '😔', Color(0xFFD6E6F8), 0.5, 'Good sleep helps your mood bounce back'),
];

Mood? moodByKey(String? k) {
  for (final m in kMoods) {
    if (m.key == k) return m;
  }
  return null;
}

/// Hours of sleep to aim for tonight, rounded to the nearest 0.5.
/// base comes from age, then the mood adds more, and a short last night adds a bit.
double sleepNeed({String? mood, int? age, double lastNight = 0}) {
  double base = 8;
  if (age != null) {
    if (age < 14) {
      base = 9.5;
    } else if (age < 18) {
      base = 9;
    } else if (age >= 65) {
      base = 7.5;
    }
  }
  var h = base + (moodByKey(mood)?.sleepDelta ?? 0);
  if (lastNight > 0 && lastNight < 6) h += 0.5;
  h = (h * 2).round() / 2;
  return h.clamp(6.5, 10.5).toDouble();
}

/// Today's exercise goal for a mood (shown on Home, nothing to type).
class ExercisePlan {
  final String type; // Walk, Run or Bike
  final double km;
  const ExercisePlan(this.type, this.km);
}

ExercisePlan? exerciseGoal(String? mood) {
  switch (mood) {
    case 'happy':
      return const ExercisePlan('Run', 3);
    case 'calm':
      return const ExercisePlan('Walk', 3);
    case 'energetic':
      return const ExercisePlan('Bike', 8);
    case 'tired':
      return const ExercisePlan('Walk', 1);
    case 'stressed':
      return const ExercisePlan('Walk', 2);
    case 'sad':
      return const ExercisePlan('Walk', 2);
  }
  return null;
}

/// Glasses of water to aim for today, by mood (a simple guide, not medical advice).
int waterGoal(String? mood) {
  switch (mood) {
    case 'energetic':
      return 10; // more active
    case 'tired':
    case 'stressed':
      return 9;
    default:
      return 8;
  }
}

/// Used when Gemini is not set up yet or fails, so the app always works.
/// Each entry: [title, subtitle, emoji]
const Map<String, List<List<String>>> kFallbackHabits = {
  'happy': [
    ['Share the joy', 'Message someone you like', '💌'],
    ['Dance break', 'One song, full energy', '💃'],
    ['Drink water', 'Every 2 hours', '💧'],
    ['Gratitude note', '3 good things today', '📓'],
    ['Go for a walk', '20 minutes outside', '🚶'],
    ['Learn something new', '15 minutes', '🧠'],
    ['Compliment someone', 'Make their day', '💛'],
    ['Healthy meal', 'Colourful plate', '🥗'],
    ['Sleep on time', 'Before 11 PM', '🌙'],
    ['Stretch', '5 minutes', '🤸'],
  ],
  'calm': [
    ['Meditate', 'For 10 minutes', '🧘'],
    ['Read a book', '10 pages', '📖'],
    ['Drink water', 'Every 2 hours', '💧'],
    ['Journal', 'Write a few lines', '📓'],
    ['Slow walk', '20 minutes', '🌿'],
    ['Herbal tea', 'No screens while sipping', '🍵'],
    ['Tidy one corner', '10 minutes', '🧹'],
    ['Deep breathing', '2 minutes', '🌬️'],
    ['Plan tomorrow', '3 tasks only', '🗒️'],
    ['Sleep on time', 'Before 11 PM', '🌙'],
  ],
  'energetic': [
    ['Workout', 'For 30 minutes', '🏋️'],
    ['Jog or cycle', '3 km', '🏃'],
    ['Drink water', 'Every hour', '💧'],
    ['Protein meal', 'After your workout', '🍳'],
    ['Stairs not lift', 'All day', '🪜'],
    ['Tackle the hard task', 'First thing', '🎯'],
    ['Skipping rope', '100 jumps', '🪢'],
    ['Stretch', 'Cool down 5 minutes', '🤸'],
    ['Learn a skill', '20 minutes', '🧠'],
    ['Sleep on time', 'Recover well', '🌙'],
  ],
  'tired': [
    ['Drink water', 'Every hour', '💧'],
    ['Power nap', '20 minutes only', '😴'],
    ['Light stretch', '5 minutes', '🤸'],
    ['Fresh air', '10 minutes outside', '🌤️'],
    ['Eat something light', 'Fruit or nuts', '🍎'],
    ['Do one small task', 'Just one', '✅'],
    ['Less caffeine', 'Max 1 cup', '☕'],
    ['Screen-free hour', 'Before bed', '📵'],
    ['Early sleep', 'Before 10 PM', '🌙'],
    ['Gentle walk', '10 minutes', '🚶'],
  ],
  'stressed': [
    ['Box breathing', '4 rounds', '🌬️'],
    ['Meditate', 'For 10 minutes', '🧘'],
    ['Brain dump', 'Write everything down', '📓'],
    ['Go for a walk', '20 minutes', '🚶'],
    ['Drink water', 'Every 2 hours', '💧'],
    ['Say no once', 'Protect your time', '🛑'],
    ['Call a friend', '10 minutes', '📞'],
    ['Stretch neck & shoulders', '5 minutes', '🤸'],
    ['Phone away', 'Last hour of the day', '📵'],
    ['Sleep on time', 'Before 10:30 PM', '🌙'],
  ],
  'sad': [
    ['Talk to someone', 'A friend or family', '💬'],
    ['Sunlight', '15 minutes outside', '☀️'],
    ['Drink water', 'Every 2 hours', '💧'],
    ['Favourite song', 'Listen mindfully', '🎧'],
    ['Write feelings', 'A few lines', '📓'],
    ['Gentle walk', '15 minutes', '🚶'],
    ['Warm meal', 'Something comforting', '🍲'],
    ['Do one kind thing', 'For yourself', '💛'],
    ['Light stretch', '5 minutes', '🤸'],
    ['Sleep on time', 'Before 11 PM', '🌙'],
  ],
};
