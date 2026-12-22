# Habit Buddy (Flutter + Supabase)

Android app: habit tracker, streaks, challenges with leaderboards, friends with
real-time chat, health-band screen, profile, and a buddy assistant.
Build it into an `.apk` and install it directly. No Play Store and no hosting needed.

## 1. Install the tools (one time)
1. Flutter SDK: https://docs.flutter.dev/get-started/install
2. Android Studio (for the Android SDK) and accept the licences: `flutter doctor --android-licenses`
3. Run `flutter doctor` until Flutter, Android toolchain and a device/emulator are ticked.

## 2. Create the Supabase backend (free)
1. Go to https://supabase.com, create a free account and a **New project**.
2. **SQL Editor -> New query**, paste all of `supabase/schema.sql`, press **Run**.
   (Do this BEFORE you create any account in the app.)
3. **Authentication -> Providers -> Email**: turn **off** "Confirm email"
   (otherwise every new user has to click an email link before logging in).
4. **Project Settings -> API**: copy the **Project URL** and the **anon public** key.
5. Open `lib/config.dart` and paste them in.

## 3. Generate the Android project and run
Windows: double-click `setup.bat`   |   macOS/Linux: `bash setup.sh`

Then plug in an Android phone (USB debugging on) or start an emulator:
```
flutter run
```

## 4. Build the APK
```
flutter build apk --release
```
File: `build/app/outputs/flutter-apk/app-release.apk`. Send it to a phone
(WhatsApp / Drive / USB), allow "Install unknown apps", and install.

## 5. Test with two users
Install on two phones (or phone + emulator), sign up two accounts, copy the username shown on
Habits -> Friends, add each other, then chat and join the same challenge.

## What is real and what is demo

| Feature | Status |
|---|---|
| Sign up / log in / forgot password (email) | Real (Supabase Auth) |
| Habits, streaks, history, water/sleep/workout | Real, saved per user |
| Profile (name, username, avatar, phone, age, goal) | Real; phone and age are private |
| Challenges + leaderboard | Real, shared between users |
| Friends + chat | Real-time (Supabase Realtime) |
| Anti-cheat | Real, enforced on the server (see below) |
| Report a player | Real, saved in the `reports` table |
| Health band | **Demo only.** Connect/disconnect is stored, readings are simulated |
| Google / Apple sign-in buttons | Need the provider enabled in Supabase, otherwise show a message |
| Assistant ("Hello, how can I help you?") | Simple rules using your own data, not an AI model |
| Push notifications / reminders | Not included |

## Anti-cheat (supabase/schema.sql -> `log_challenge`)
Challenge points can only be changed through this server function:
- 30-minute cooldown between logs, using the server clock
- Max 30 points per challenge per day
- Self-reported log = 10 points; log with a connected band = 20 points ("verified")
- Users cannot edit points directly (Row Level Security has no update policy)
- Players can be reported from the leaderboard

## Known limits (good for your report's "future work")
- Real band data needs the Android Health Connect API (`health` package) and a real device.
- Friends are added directly by username, with no accept/decline step.
- Leaderboards refresh every 15 s or on pull-to-refresh; only chat is live.
- No push notifications; add Firebase Cloud Messaging or `flutter_local_notifications`.
- The "verified" flag trusts that a band is connected, not the band's actual data.

## Files
```
lib/main.dart            app start + login/app switch
lib/config.dart          <- your Supabase URL and key
lib/app_state.dart       user data (habits, stats, bands)
lib/screens/             login, home, tracker, habits (challenges+friends), chat,
                         settings, profile, assistant, shell (bottom nav)
lib/widgets/             mascots (drawn in code), cards, buttons, nav bar
supabase/schema.sql      tables, security rules, functions, realtime, sample challenges
```
