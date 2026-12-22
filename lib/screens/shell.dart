import 'package:flutter/material.dart';

import '../app_state.dart';
import '../chat_notifier.dart';
import '../live_health.dart';
import '../presence.dart';
import '../update_checker.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'habits_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'tracker_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _i = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // start live steps / band once the user's data (and saved band) is loaded
    app.load().then((_) {
      live.start();
      chatNotifier.start(); // phone alerts for new friend / group messages
      presence.start(); // green "online" dot for friends
      _finalizeChallenges(); // winners of ended challenges get their reward notification
      if (mounted) UpdateChecker.check(context); // "Update now" popup when your website has a newer build
    });
  }

  Future<void> _finalizeChallenges() async {
    try {
      await sb.rpc('finalize_ended_challenges');
      await app.refreshUnread();
    } catch (_) {} // before update_6.sql: ignored
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) UpdateChecker.check(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    live.stop();
    chatNotifier.stop();
    presence.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      body: Stack(children: [
        IndexedStack(index: _i, children: [
          HomeScreen(onNav: (i) => setState(() => _i = i)),
          const TrackerScreen(),
          HabitsScreen(active: _i == 2),
          const SettingsScreen(),
        ]),
        Positioned(
          left: 12,
          right: 12,
          bottom: bottom + 10,
          child: BottomNav(index: _i, onTap: (i) => setState(() => _i = i)),
        ),
      ]),
    );
  }
}
