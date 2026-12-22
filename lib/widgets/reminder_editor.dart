import 'package:flutter/material.dart';

import '../app_state.dart';
import '../reminder_plan.dart';
import '../theme.dart';

/// "Remind me" switch with the options under it. Used in the Add habit popup
/// and in the habit's reminder settings.
class ReminderEditor extends StatelessWidget {
  final ReminderPlan plan;
  final ValueChanged<ReminderPlan> onChanged;
  const ReminderEditor({super.key, required this.plan, required this.onChanged});

  Future<void> _pickTime(BuildContext context, int h, int m, void Function(int, int) set) async {
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h, minute: m));
    if (r != null) set(r.hour, r.minute);
  }

  Widget _chip(String label, bool on, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(color: on ? C.indigo : C.field, borderRadius: BorderRadius.circular(13)),
          child: Text(label, style: t(12, w: FontWeight.w700, color: on ? Colors.white : C.ink)),
        ),
      );

  Widget _timeBox(BuildContext context, String label, int h, int m, void Function(int, int) set) => Expanded(
        child: GestureDetector(
          onTap: () => _pickTime(context, h, m, set),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.schedule_rounded, size: 17, color: C.indigo),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: t(10, color: C.mute)),
                Text(ReminderPlan.fmt(h, m), style: t(12, w: FontWeight.w800)),
              ]),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = plan;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
      decoration: BoxDecoration(color: const Color(0xFFF7F6FD), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: const Color(0xFFE9E6FB), borderRadius: BorderRadius.circular(11)),
            child: Icon(p.on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                size: 19, color: C.indigo),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Remind me', style: t(13, w: FontWeight.w800)),
              Text(p.summary, style: t(11, color: C.mute)),
            ]),
          ),
          Switch(
            value: p.on,
            activeThumbColor: Colors.white,
            activeTrackColor: C.indigo,
            onChanged: (v) => onChanged(p.copyWith(on: v)),
          ),
        ]),
        if (p.on) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _chip('⏰ Alarm at a time', p.type == 'time', () => onChanged(p.copyWith(type: 'time'))),
            _chip('🔁 Repeat all day', p.type == 'interval', () => onChanged(p.copyWith(type: 'interval'))),
          ]),
          const SizedBox(height: 10),
          if (p.type == 'time')
            Row(children: [
              _timeBox(context, 'Rings at', p.hour, p.minute, (h, m) => onChanged(p.copyWith(hour: h, minute: m))),
              const Spacer(),
            ])
          else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in const [30, 60, 120, 180])
                _chip(e < 60 ? '$e min' : '${e ~/ 60} h', p.everyMin == e, () => onChanged(p.copyWith(everyMin: e))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _timeBox(context, 'From', p.fromH, p.fromM, (h, m) => onChanged(p.copyWith(fromH: h, fromM: m))),
              const SizedBox(width: 8),
              _timeBox(context, 'Until', p.toH, p.toM, (h, m) => onChanged(p.copyWith(toH: h, toM: m))),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 2),
              child: Text('${p.slots} alert${p.slots == 1 ? '' : 's'} a day', style: t(10, color: C.mute)),
            ),
          ],
        ],
      ]),
    );
  }
}

/// Popup to change the reminder of an existing habit.
Future<void> showReminderDialog(BuildContext context, Map<String, dynamic> habit) async {
  var plan = ReminderPlan.fromRow(habit);
  final save = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('${habit['icon']}', style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(child: Text('${habit['title']}', style: t(17, w: FontWeight.w800), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 14),
            ReminderEditor(plan: plan, onChanged: (p) => setS(() => plan = p)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _btn('Cancel', C.field, C.ink, () => Navigator.pop(ctx, false))),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: _btn('Save', C.indigo, Colors.white, () => Navigator.pop(ctx, true))),
            ]),
          ]),
        ),
      ),
    ),
  );
  if (save == true) await app.setHabitReminder(habit['id'].toString(), plan);
}

Widget _btn(String label, Color bg, Color fg, VoidCallback onTap) => Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Center(child: Text(label, style: t(13, w: FontWeight.w800, color: fg))),
        ),
      ),
    );
