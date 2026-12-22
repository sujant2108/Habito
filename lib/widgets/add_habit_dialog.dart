import 'package:flutter/material.dart';

import '../reminder_plan.dart';
import '../theme.dart';
import 'common.dart';
import 'reminder_editor.dart';

const _emojis = ['💧', '🏋️', '🧘', '📖', '📓', '🏃', '🥗', '🍎', '😴', '🚶', '🎧', '🧠', '☀️', '💊', '🪥', '✅'];
const _times = ['Morning', 'Afternoon', 'Evening', 'Night', 'Anytime'];

/// App-styled "New habit" popup.
/// Returns {'title', 'subtitle', 'icon', 'plan'} or null if cancelled.
Future<Map<String, dynamic>?> showAddHabitDialog(BuildContext context) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => const _AddHabitDialog(),
  );
}

class _AddHabitDialog extends StatefulWidget {
  const _AddHabitDialog();
  @override
  State<_AddHabitDialog> createState() => _AddHabitDialogState();
}

class _AddHabitDialogState extends State<_AddHabitDialog> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  String _icon = '✅';
  String _time = 'Anytime';
  bool _showError = false;
  ReminderPlan _plan = const ReminderPlan();
  bool _touched = false; // once the user edits the reminder, stop guessing

  /// Suggests a reminder from the name/timing: "Drink water" -> repeat alerts, "Sleep early 11 PM" -> alarm.
  void _guess() {
    if (_touched) return;
    setState(() => _plan = ReminderPlan.guess(_title.text, '$_time ${_note.text}'));
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    final note = _note.text.trim();
    Navigator.pop(context, {
      'title': title,
      'subtitle': [_time, if (note.isNotEmpty) note].join(' · '),
      'icon': _icon,
      'plan': _plan,
    });
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 14),
        child: Text(s, style: t(12, w: FontWeight.w800, color: const Color(0xFF555555))),
      );

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(15)),
                child: Center(child: Text(_icon, style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('New habit', style: t(18, w: FontWeight.w800)),
                  Text('Small steps, every day', style: t(11, color: C.mute)),
                ]),
              ),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(color: C.field, shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 17, color: C.mute),
                ),
              ),
            ]),
            _label('Habit name'),
            TextField(
              controller: _title,
              autofocus: true,
              maxLength: 30,
              textCapitalization: TextCapitalization.sentences,
              style: t(14),
              onChanged: (_) {
                if (_showError) setState(() => _showError = false);
                _guess();
              },
              decoration: fieldDeco('e.g. Drink water', error: _showError).copyWith(counterText: ''),
            ),
            if (_showError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text('Please give your habit a name', style: t(11, color: C.pink)),
              ),
            _label('Pick an icon'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in _emojis)
                GestureDetector(
                  onTap: () => setState(() => _icon = e),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _icon == e ? const Color(0xFFE9E6FB) : C.field,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: _icon == e ? C.indigo : Colors.transparent, width: 1.5),
                    ),
                    child: Center(child: Text(e, style: const TextStyle(fontSize: 19))),
                  ),
                ),
            ]),
            _label('When'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final w in _times)
                GestureDetector(
                  onTap: () {
                    setState(() => _time = w);
                    _guess();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _time == w ? C.indigo : C.field,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(w, style: t(12, w: FontWeight.w700, color: _time == w ? Colors.white : C.ink)),
                  ),
                ),
            ]),
            _label('Details (optional)'),
            TextField(
              controller: _note,
              maxLength: 24,
              style: t(14),
              onChanged: (_) => _guess(),
              decoration: fieldDeco('e.g. For 10 minutes').copyWith(counterText: ''),
            ),
            _label('Reminder'),
            ReminderEditor(
              plan: _plan,
              onChanged: (p) => setState(() {
                _plan = p;
                _touched = true;
              }),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: _btn('Cancel', C.field, C.ink, () => Navigator.pop(context)),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _btn('Add habit', C.indigo, Colors.white, _save),
              ),
            ]),
          ]),
        ),
      ),
    );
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
}
