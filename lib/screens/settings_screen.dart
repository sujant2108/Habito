import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../live_health.dart';
import '../reminders.dart';
import '../util.dart';
import '../widgets/band_card.dart';
import '../widgets/common.dart';
import '../widgets/reminder_card.dart';
import '../widgets/sound_card.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {

  Future<void> _editName() async {
    final ctl = TextEditingController(text: app.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit name', style: t(16, w: FontWeight.w800)),
        content: TextField(controller: ctl, autofocus: true, maxLength: 24),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    final n = ctl.text.trim();
    if (ok == true && n.isNotEmpty) {
      try {
        await sb.from('profiles').update({'name': n}).eq('id', myId);
        await app.load();
      } catch (e) {
        if (mounted) toast(context, errText(e));
      }
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out of Habito?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok == true) {
      live.reset();
      await reminders.sync(const []);
      app.reset();
      await sb.auth.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final now = DateTime.now();
        const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        final histDays = List.generate(7, (i) => DateTime(now.year, now.month, now.day - i));

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF8678E4), Color(0xFFA99BEF), Color(0xFFF7F5FD)],
              stops: [0.0, 0.25, 0.5],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 120),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
                  child: Text('Settings', style: t(18, w: FontWeight.w800, color: Colors.white)),
                ),
                AppCard(
                  child: Column(children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: const BoxDecoration(color: Color(0xFFFFF3E6), shape: BoxShape.circle),
                      child: Center(child: Text(app.avatar, style: const TextStyle(fontSize: 46))),
                    ),
                    const SizedBox(height: 6),
                    Text(app.name, style: t(18, w: FontWeight.w800)),
                    Text(sb.auth.currentUser?.email ?? '', style: t(11, color: C.mute)),
                    Text('@${app.username}', style: t(11, color: C.mute)),
                    const SizedBox(height: 8),
                    PillButton('Edit name', bg: C.lav, fg: C.ink, onTap: _editName),
                  ]),
                ),
                const SizedBox(height: 12),
                AppCard(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
                  },
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: const Color(0xFFF1F0FB), borderRadius: BorderRadius.circular(15)),
                      child: const Icon(Icons.person_rounded, color: C.indigo),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('My profile', style: t(14, w: FontWeight.w800)),
                        Text('Photo, name, username, phone, age and goal', style: t(11, color: C.mute)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ]),
                ),
                const SizedBox(height: 12),
                // ---------- history ----------
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Habit history', style: t(14, w: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (var i = 0; i < histDays.length; i++)
                      Builder(builder: (context) {
                        final d = histDays[i];
                        final c = app.dayCount[ymd(d)] ?? 0;
                        final tot = app.total == 0 ? 1 : app.total;
                        final label = i == 0 ? 'Today' : (i == 1 ? 'Yesterday' : wd[d.weekday - 1]);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            SizedBox(width: 76, child: Text(label, style: t(12, w: FontWeight.w700))),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: (c / tot).clamp(0.0, 1.0).toDouble(),
                                  minHeight: 8,
                                  color: c >= tot ? C.green : C.orange,
                                  backgroundColor: const Color(0xFFEBEAF5),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 38,
                              child: Text('$c/${app.total}', textAlign: TextAlign.right, style: t(11, color: C.mute)),
                            ),
                          ]),
                        );
                      }),
                  ]),
                ),
                const SizedBox(height: 12),
                // ---------- health band (real data via Health Connect) ----------
                const BandCard(),
                const SizedBox(height: 12),
                // ---------- reminders & alarms ----------
                const ReminderCard(),
                const SizedBox(height: 12),
                // ---------- sounds + chat alerts ----------
                const SoundCard(),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _logout,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: C.pink,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    child: Text('Log out', style: t(14, w: FontWeight.w800, color: C.pink)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
