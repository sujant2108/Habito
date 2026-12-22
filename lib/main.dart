import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'reminders.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Show the splash immediately; Supabase and reminders start up behind it.
  runApp(const HabitBuddyApp());
}

class HabitBuddyApp extends StatelessWidget {
  const HabitBuddyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Habito',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const BootGate(),
      );
}

/// Splash first. Then: not signed in -> Login, already signed in -> app Home.
class BootGate extends StatefulWidget {
  const BootGate({super.key});
  @override
  State<BootGate> createState() => _BootGateState();
}

class _BootGateState extends State<BootGate> {
  late Future<void> _boot = _start();

  Future<void> _start() async {
    final minSplash = Future.delayed(const Duration(milliseconds: 1200)); // so the logo is seen
    if (isConfigured) {
      await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
    }
    reminders.init().catchError((_) {}); // notification channels + time zone
    await minSplash;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _boot,
        builder: (context, snap) {
          if (snap.hasError) {
            return SplashScreen(
              error: 'Could not start: ${snap.error}',
              onRetry: () => setState(() => _boot = _start()),
            );
          }
          if (snap.connectionState != ConnectionState.done) return const SplashScreen();
          return isConfigured ? const AuthGate() : const SetupNeeded();
        },
      );
}

/// Shows Login when signed out, the app when signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, _) {
          final session = Supabase.instance.client.auth.currentSession;
          if (session == null) return const LoginScreen();
          return Shell(key: ValueKey(session.user.id));
        },
      );
}

class SetupNeeded extends StatelessWidget {
  const SetupNeeded({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🔧', style: TextStyle(fontSize: 54)),
                const SizedBox(height: 12),
                Text('Connect Supabase first', style: t(22, w: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(
                  'Open lib/config.dart and paste your Supabase Project URL and anon key. '
                  'Then run the app again.',
                  textAlign: TextAlign.center,
                  style: t(14, color: C.mute),
                ),
              ]),
            ),
          ),
        ),
      );
}
