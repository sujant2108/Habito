import 'package:flutter/material.dart';

import '../app_state.dart';
import '../mood.dart';
import '../reminder_plan.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/add_habit_dialog.dart';
import '../widgets/common.dart';
import '../widgets/reminder_editor.dart';
import '../widgets/mascot.dart';
import 'assistant_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNav;
  const HomeScreen({super.key, required this.onNav});

  Future<void> _addHabit(BuildContext context) async {
    final r = await showAddHabitDialog(context);
    if (r != null) {
      await app.addHabit('${r['title']}', '${r['subtitle']}', '${r['icon']}', plan: r['plan'] as ReminderPlan?);
    }
  }

  Future<void> _pickMood(BuildContext context, Mood m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(children: [
          Text(m.emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 10),
          Expanded(child: Text('Feeling ${m.label.toLowerCase()} today?')),
        ]),
        content: Text(
          "We'll build today's habits and your sleep advice for this mood. You can't change it until tomorrow.",
          style: t(13, color: const Color(0xFF555555)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Yes, that's me")),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final err = await app.setMood(m.key);
    if (!context.mounted) return;
    toast(context, err ?? (app.lastMoodFromAi ? "Today's habits are ready ✨ (made by AI)" : "Today's habits are ready ✨"));
  }

  Widget _moodCard(BuildContext context) {
    if (app.moodBusy) {
      return AppCard(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        child: Row(children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 14),
          Text('Building your habits for today…', style: t(13, w: FontWeight.w700)),
        ]),
      );
    }
    final m = app.moodInfo;
    if (m != null) {
      return AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: m.color, shape: BoxShape.circle),
            child: Center(child: Text(m.emoji, style: const TextStyle(fontSize: 22))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Feeling ${m.label.toLowerCase()} today', style: t(13, w: FontWeight.w800)),
              Text('Habits updated · sleep ~${fmtNum(app.sleepGoal)} h tonight', style: t(11, color: C.mute)),
            ]),
          ),
        ]),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text('How are you feeling today?', style: t(13, w: FontWeight.w800)),
        ),
        Row(children: [
          for (final m in kMoods)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _pickMood(context, m),
                child: Column(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: m.color, shape: BoxShape.circle),
                    child: Center(child: Text(m.emoji, style: const TextStyle(fontSize: 20))),
                  ),
                  const SizedBox(height: 4),
                  Text(m.label, style: t(9, w: FontWeight.w700, color: const Color(0xFF555555))),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }

  /// Long-press on a habit: reminder settings or delete.
  Future<void> _habitOptions(BuildContext context, Map<String, dynamic> h) async {
    final plan = ReminderPlan.fromRow(h);
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(color: const Color(0xFFE2E0EE), borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Text('${h['icon']}', style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(child: Text('${h['title']}', style: t(17, w: FontWeight.w800), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 12),
            _sheetRow(Icons.notifications_active_rounded, C.indigo, 'Reminder', plan.summary, () => Navigator.pop(ctx, 'remind')),
            _sheetRow(Icons.delete_outline_rounded, C.pink, 'Delete habit', 'Removes it and its history', () => Navigator.pop(ctx, 'delete')),
          ]),
        ),
      ),
    );
    if (!context.mounted) return;
    if (pick == 'remind') {
      await showReminderDialog(context, h);
    } else if (pick == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Delete "${h['title']}"?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
          ],
        ),
      );
      if (ok == true) await app.deleteHabit(h['id'].toString());
    }
  }

  Widget _sheetRow(IconData icon, Color color, String title, String sub, VoidCallback tap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: t(13, w: FontWeight.w800)),
                Text(sub, style: t(11, color: C.mute)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: C.mute),
          ]),
        ),
      );

  Widget _stat(Widget icon, String label, String value, String unit, VoidCallback onTap, [VoidCallback? onLong]) => Expanded(
        child: GestureDetector(
          onLongPress: onLong,
          child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(children: [
            SizedBox(height: 32, child: Center(child: icon)),
            const SizedBox(height: 4),
            Text(label, style: t(11, w: FontWeight.w700, color: const Color(0xFF555555))),
            Text(value, style: t(20, w: FontWeight.w800).copyWith(height: 1.15)),
            Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(10, color: C.mute)),
          ]),
        ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final left = app.total - app.done;
        final plan = exerciseGoal(app.mood);
        final waterTarget = waterGoal(app.mood);
        final next = app.habits.cast<Map<String, dynamic>?>().firstWhere(
            (h) => !app.doneToday.contains(h!['id'].toString()),
            orElse: () => null);
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [C.purpleTop, C.purpleMid, Colors.white],
              stops: [0.0, 0.22, 0.5],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: app.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
                children: [
                  Row(children: [
                    RoundBtn(Icons.menu_rounded, () => onNav(3), label: 'Menu'),
                    const SizedBox(width: 8),
                    RoundBtn(Icons.notifications_none_rounded, () async {
                      await Navigator.push(
                          context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                      app.refreshUnread();
                    }, badge: app.unread > 0, label: 'Notifications'),
                    const SizedBox(width: 8),
                    RoundBtn(Icons.smart_toy_rounded, () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const AssistantScreen()));
                    }, label: 'Ask buddy', custom: const BuddyPic(size: 36)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(14)),
                      child: Text("Let's start small!", style: t(11, w: FontWeight.w700, color: const Color(0xFF6A5FC4))),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 88,
                    child: Stack(children: [
                      Positioned(
                        left: 2,
                        top: 14,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Hey, ${app.name}', style: t(22, w: FontWeight.w800, color: Colors.white)),
                          Text('Ready for a good day?', style: t(12, color: Colors.white.withValues(alpha: .92))),
                        ]),
                      ),
                      const Positioned(right: 0, top: -4, child: Frog(width: 78)),
                    ]),
                  ),
                  if (app.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        color: const Color(0xFFFFEEF0),
                        padding: const EdgeInsets.all(10),
                        child: Text(app.error!, style: t(12, color: C.pink)),
                      ),
                    ),
                  Row(children: [
                    _stat(
                      const Icon(Icons.water_drop_rounded, color: C.blue, size: 30),
                      'Water',
                      '${app.water}/$waterTarget',
                      app.water >= waterTarget ? 'Goal done 🎉' : 'Glass · tap +1',
                      () async {
                        await app.addWater(1);
                        if (!context.mounted) return;
                        toast(context, app.water == waterTarget ? 'Water goal reached! 💧🎉' : '💧 Glass ${app.water} of $waterTarget');
                      },
                      () async {
                        if (app.water == 0) return;
                        await app.addWater(-1);
                        if (!context.mounted) return;
                        toast(context, 'Removed one glass (${app.water} of $waterTarget)');
                      },
                    ),
                    const SizedBox(width: 10),
                    _stat(
                        const Bear(size: 32),
                        'Sleep',
                        fmtNum(app.mood == null ? app.sleep : app.sleepGoal),
                        app.mood == null ? 'Hours' : (app.sleep > 0 ? 'goal · slept ${fmtNum(app.sleep)}h' : 'Hours goal'),
                        () async {
                      final v = await askNumber(context, 'Hours slept last night (optional)', app.sleep, hint: 'e.g. 7.5');
                      if (v != null) await app.setStat({'sleep_hours': v.clamp(0, 24)});
                    }),
                    const SizedBox(width: 10),
                    _stat(
                        Icon(
                          plan?.type == 'Walk'
                              ? Icons.directions_walk_rounded
                              : plan?.type == 'Run'
                                  ? Icons.directions_run_rounded
                                  : Icons.directions_bike_rounded,
                          color: const Color(0xFF0E8F6A),
                          size: 30,
                        ),
                        'Exercise',
                        plan?.type ?? app.exerciseType,
                        plan == null
                            ? '${fmtNum(app.exerciseKm)} Km'
                            : (app.exerciseKm > 0
                                ? '${fmtNum(app.exerciseKm)} / ${fmtNum(plan.km)} Km'
                                : '${fmtNum(plan.km)} Km goal'), () async {
                      final v = await askNumber(context, 'Distance done today (km, optional)', app.exerciseKm, hint: 'e.g. 2.5');
                      if (v != null) await app.setStat({'exercise_km': v < 0 ? 0 : v});
                    }),
                  ]),
                  const SizedBox(height: 14),
                  _moodCard(context),
                  const SizedBox(height: 14),
                  // ---------- progress ----------
                  Container(
                    height: 108,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(colors: [Color(0xFF3F48B8), Color(0xFF5560D6)]),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(children: [
                      const Positioned(left: 6, bottom: -4, child: Bear(size: 92, purple: true)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(104, 14, 14, 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text("Today's progress", style: t(12, w: FontWeight.w700, color: Colors.white)),
                          const SizedBox(height: 8),
                          Row(children: [
                            for (var i = 0; i < app.total; i++)
                              Expanded(
                                child: Container(
                                  height: 10,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    color: i < app.done ? C.orange : Colors.white.withValues(alpha: .3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            Text('${app.done}/${app.total}', style: t(11, w: FontWeight.w700, color: Colors.white)),
                          ]),
                          const Spacer(),
                          Row(children: [
                            _tag(left > 0 ? '$left habit${left == 1 ? '' : 's'} left' : 'All done!'),
                            const SizedBox(width: 6),
                            Flexible(child: _tag(next == null ? 'Rest well' : 'Next: ${next['title']}')),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: Row(children: [
                      Text("Today's Habits", style: t(14, w: FontWeight.w800)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => _addHabit(context),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(color: Color(0xFF222222), shape: BoxShape.circle),
                          child: const Icon(Icons.add, color: Colors.white, size: 17),
                        ),
                      ),
                    ]),
                  ),
                  if (app.habits.isEmpty && !app.loading)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('No habits yet. Tap + to add one.', style: t(13, color: C.mute)),
                    ),
                  for (final h in app.habits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        color: C.field,
                        shadow: false,
                        radius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () => app.toggleHabit(h['id'].toString()),
                        onLongPress: () => _habitOptions(context, h),
                        child: Row(children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
                            child: Center(child: Text('${h['icon']}', style: const TextStyle(fontSize: 17))),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${h['title']}', style: t(13, w: FontWeight.w800)),
                              Row(children: [
                                Flexible(child: Text('${h['subtitle']}', overflow: TextOverflow.ellipsis, style: t(11, color: C.mute))),
                                if (h['remind_on'] == true) ...[
                                  const SizedBox(width: 5),
                                  const Icon(Icons.notifications_active_rounded, size: 12, color: C.indigo),
                                ],
                              ]),
                            ]),
                          ),
                          _check(app.doneToday.contains(h['id'].toString())),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _tag(String s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), borderRadius: BorderRadius.circular(10)),
        child: Text(s, overflow: TextOverflow.ellipsis, style: t(10, w: FontWeight.w700, color: Colors.white)),
      );

  static Widget _check(bool on) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? C.green : Colors.white,
          border: Border.all(color: on ? C.green : const Color(0xFFD8D8E4), width: 2),
        ),
        child: on ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
      );
}
