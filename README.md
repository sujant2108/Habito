# Habito

Habito is a habit tracker app I built with Flutter and Supabase. You can track habits and streaks, join challenges with friends, chat with them and talk to a buddy assistant.

## Features

- Sign up, log in and reset password by email
- Track habits, streaks, water, sleep and workouts
- Challenges with leaderboards
- Add friends and chat in real time
- Profile with avatar and goal (phone and age are private)
- Report players from the leaderboard
- Buddy assistant using Gemini
- Reminders

The health band screen is only a demo for now, so its readings are not real. Google and Apple login work only if you enable them in Supabase.

## How to run

1. Install [Flutter](https://docs.flutter.dev/get-started/install) and Android Studio. Then run `flutter doctor`.
2. Create a free project on [Supabase](https://supabase.com).
3. Open SQL Editor, paste everything from `supabase/schema.sql` and run it.
4. For easy testing, turn off "Confirm email" in the Email provider settings.
5. Put your Project URL and anon key in `lib/config.dart`.
6. Run `setup.bat` (Windows) or `bash setup.sh` (Mac/Linux).
7. Connect your phone and run `flutter run`.

The assistant also needs `GEMINI_API_KEY` in Supabase secrets and its server function, which is not in this repo yet.

## Build APK

```
flutter build apk --release
```

You will find it at `build/app/outputs/flutter-apk/app-release.apk`.

## Anti-cheat

Points are added only by the server, so users can't edit them directly.

- 30 minute gap between logs
- Maximum 30 points per challenge per day
- Normal log gives 10 points, log with a connected band gives 20

## What I want to improve

- Use real band data with Health Connect
- Add friend requests (accept/decline)
- Make leaderboards update live
- Add push notifications
- Check real band data before marking a log as verified