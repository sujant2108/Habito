import 'package:flutter/material.dart';

import '../reminders.dart';
import '../theme.dart';
import 'common.dart';

/// Settings card: are alerts allowed, and a button to test them.
class ReminderCard extends StatefulWidget {
  const ReminderCard({super.key});
  @override
  State<ReminderCard> createState() => _ReminderCardState();
}

class _ReminderCardState extends State<ReminderCard> {
  bool? _notif, _exact;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = await reminders.notificationsAllowed();
    final e = await reminders.exactAllowed();
    if (mounted) {
      setState(() {
        _notif = n;
        _exact = e;
      });
    }
  }

  Widget _row(String title, String sub, bool? ok, String action, VoidCallback tap) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          Icon(ok == true ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              size: 20, color: ok == true ? C.green : C.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t(13, w: FontWeight.w800)),
              Text(sub, style: t(11, color: C.mute)),
            ]),
          ),
          if (ok != true) PillButton(action, bg: C.indigo, fg: Colors.white, onTap: tap),
        ]),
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
            child: const Icon(Icons.alarm_rounded, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Reminders & alarms', style: t(14, w: FontWeight.w800)),
              Text('Long-press a habit on Home to set its reminder', style: t(11, color: C.mute)),
            ]),
          ),
        ]),
        _row('Notifications', _notif == true ? 'Allowed' : 'Needed for reminders', _notif, 'Allow', () async {
          await reminders.askPermission();
          _load();
        }),
        _row('Exact alarm time', _exact == true ? 'Bedtime alarm rings on the minute' : 'Lets the bedtime alarm ring exactly on time',
            _exact, 'Allow', () async {
          await reminders.askExact();
          Future<void>.delayed(const Duration(seconds: 2), _load);
        }),
        const SizedBox(height: 12),
        Row(children: [
          PillButton('Test reminder', bg: C.lav, fg: C.ink, onTap: () => reminders.test()),
          const SizedBox(width: 8),
          PillButton('Test alarm', bg: C.lav, fg: C.ink, onTap: () => reminders.test(alarm: true)),
        ]),
      ]),
    );
  }
}
