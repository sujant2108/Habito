import 'package:flutter/material.dart';

import '../app_state.dart';
import '../chat_notifier.dart';
import '../reminders.dart';
import '../sound_prefs.dart';
import '../theme.dart';
import 'common.dart';

/// Settings card: choose the sound for water reminders, alarms and chat messages,
/// and turn chat alerts on or off.
class SoundCard extends StatefulWidget {
  const SoundCard({super.key});
  @override
  State<SoundCard> createState() => _SoundCardState();
}

class _SoundCardState extends State<SoundCard> {
  @override
  void initState() {
    super.initState();
    SoundPrefs.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _pick(SoundCat cat, String title) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) {
        final cur = SoundPrefs.get(cat);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: Container(
                      width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E0F0), borderRadius: BorderRadius.circular(4))),
                ),
                const SizedBox(height: 14),
                Text(title, style: t(17, w: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('Tap a sound to hear it and pick it', style: t(11, color: C.mute)),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final o in soundOptions)
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(ctx, o.key),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                          child: Row(children: [
                            Text(o.emoji, style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 12),
                            Expanded(child: Text(o.label, style: t(14, w: FontWeight.w700))),
                            if (o.key == cur) const Icon(Icons.check_circle_rounded, color: C.green, size: 22),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    );
    if (chosen == null) return;
    await SoundPrefs.set(cat, chosen);
    if (mounted) setState(() {});
    await reminders.preview(cat); // you hear it right away
    if (cat != SoundCat.chat) reminders.sync(app.habits); // schedule the day's reminders with the new sound
  }

  Widget _row(IconData icon, String title, SoundCat cat) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _pick(cat, title),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Icon(icon, size: 20, color: C.indigo),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: t(13, w: FontWeight.w800)),
                Text(soundLabel(SoundPrefs.get(cat)), style: t(11, color: C.mute)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: C.mute),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: const Color(0xFFF1F0FB), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.music_note_rounded, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sounds & chat alerts', style: t(14, w: FontWeight.w800)),
              Text('Pick the sound you like for each alert', style: t(11, color: C.mute)),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        _row(Icons.water_drop_rounded, 'Water & habit reminders', SoundCat.reminder),
        const Divider(height: 1, color: Color(0xFFF0EFF8)),
        _row(Icons.alarm_rounded, 'Alarms (bedtime)', SoundCat.alarm),
        const Divider(height: 1, color: Color(0xFFF0EFF8)),
        _row(Icons.chat_bubble_rounded, 'Chat messages', SoundCat.chat),
        const Divider(height: 1, color: Color(0xFFF0EFF8)),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const Icon(Icons.notifications_active_rounded, size: 20, color: C.indigo),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Message notifications', style: t(13, w: FontWeight.w800)),
                Text('Alert me when a friend or group messages me', style: t(11, color: C.mute)),
              ]),
            ),
            Switch(
              value: SoundPrefs.chatAlerts,
              activeColor: C.indigo,
              onChanged: (v) async {
                await SoundPrefs.setChatAlerts(v);
                chatNotifier.start(); // restarts the listeners (chat alerts follow the switch, challenge-win alerts stay on)
                if (mounted) setState(() {});
              },
            ),
          ]),
        ),
      ]),
    );
  }
}
