import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/mascot.dart';
import '../widgets/steps_card.dart';
import 'report_screen.dart';

class TrackerScreen extends StatelessWidget {
  const TrackerScreen({super.key});

  static const _dow = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const _letters = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  Widget _dot(int i, int todayIdx, DateTime date) {
    final key = ymd(date);
    final done = app.dayComplete(key);
    final isToday = i == todayIdx;
    if (i > todayIdx) {
      return Text('${date.day}', style: t(11, color: C.mute));
    }
    if (done) {
      return Container(
        width: isToday ? 24 : 22,
        height: isToday ? 24 : 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isToday ? Colors.white : C.pink,
          boxShadow: isToday ? const [BoxShadow(color: C.pink, spreadRadius: 3)] : null,
        ),
        child: Icon(Icons.check, size: 13, color: isToday ? C.pink : Colors.white),
      );
    }
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: isToday ? const [BoxShadow(color: C.pink, spreadRadius: 3)] : null,
      ),
      child: Center(child: Text('${date.day}', style: t(10, w: FontWeight.w700, color: C.pink))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final now = DateTime.now();
        final todayIdx = now.weekday % 7; // Sunday = 0
        final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - todayIdx + i));
        final streak = app.streak;
        final w = app.water;
        final water = w;
        final level = water < 3 ? 'Poor' : (water < 6 ? 'Okay' : 'Good');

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
            child: RefreshIndicator(
              onRefresh: app.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 120),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
                    child: Row(children: [
                      Text('My Habits Tracker', style: t(17, w: FontWeight.w800, color: Colors.white)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(
                              text: "I'm on a $streak day streak on Habito! 🔥 ${app.done}/${app.total} habits done today."));
                          toast(context, 'Streak copied. Paste it to share!');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .35), borderRadius: BorderRadius.circular(14)),
                          child: const Row(children: [
                            Icon(Icons.checklist_rounded, color: Colors.white, size: 16),
                            SizedBox(width: 8),
                            Icon(Icons.share_outlined, color: Colors.white, size: 16),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                  // ---------- streak ----------
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(children: [
                      SizedBox(
                        width: 130,
                        height: 120,
                        child: Stack(alignment: Alignment.center, children: [
                          Container(
                            width: 130,
                            height: 120,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(colors: [Color(0x99FF9AA8), Color(0x00FF9AA8)]),
                            ),
                          ),
                          const Bear(size: 82, purple: true),
                        ]),
                      ),
                      Text('$streak Day${streak == 1 ? '' : 's'} Streak', style: t(15, w: FontWeight.w800)),
                      Text('Rise and Good', style: t(11, color: C.mute)),
                      const SizedBox(height: 10),
                      Row(children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Center(
                              child: Text(_dow[i],
                                  style: t(10,
                                      w: i == todayIdx ? FontWeight.w800 : FontWeight.w600,
                                      color: i == todayIdx ? C.pink : C.mute)),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 30,
                        child: Stack(alignment: Alignment.center, children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: (todayIdx + 1) / 7,
                              child: Container(
                                height: 30,
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFFD2D9), borderRadius: BorderRadius.circular(16)),
                              ),
                            ),
                          ),
                          Row(children: [
                            for (var i = 0; i < 7; i++) Expanded(child: Center(child: _dot(i, todayIdx, days[i]))),
                          ]),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Text('${app.done} / ${app.total} Habits completed today', style: t(11, color: const Color(0xFF777777))),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  // ---------- live steps ----------
                  const StepsCard(),
                  const SizedBox(height: 10),
                  // ---------- tonight's sleep advice ----------
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: const Color(0xFFE9E6FB), borderRadius: BorderRadius.circular(15)),
                        child: const Center(child: Text('🌙', style: TextStyle(fontSize: 22))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('You need ~${fmtNum(app.sleepGoal)} h of sleep tonight', style: t(13, w: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            app.moodInfo == null
                                ? 'Pick your mood on Home for advice made for you today'
                                : '${app.moodInfo!.emoji} ${app.moodInfo!.sleepWhy}'
                                    '${app.sleep > 0 ? ' · last night ${fmtNum(app.sleep)} h' : ''}',
                            style: t(11, color: C.mute),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  // ---------- sleep + workout ----------
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: AppCard(
                        onTap: () async {
                          final v = await askNumber(context, 'Hours slept last night', app.sleep, hint: 'e.g. 7.5');
                          if (v != null) await app.setStat({'sleep_hours': v.clamp(0, 24)});
                        },
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Sleep time', style: t(12, w: FontWeight.w800)),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 48,
                            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              for (var i = 0; i < 7; i++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                                    child: Container(
                                      decoration: BoxDecoration(color: const Color(0xFFEEEEF4), borderRadius: BorderRadius.circular(3)),
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: FractionallySizedBox(
                                          heightFactor:
                                              (numD(app.stats[ymd(days[i])]?['sleep_hours']) / 10).clamp(0.0, 1.0).toDouble(),
                                          child: Container(
                                            decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(3)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 3),
                          Row(children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(child: Center(child: Text(_letters[i], style: t(9, color: C.mute)))),
                          ]),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppCard(
                        onTap: () => app.setStat({'workout_hours': (app.workout + 0.5).clamp(0, 24)}),
                        onLongPress: () => app.setStat({'workout_hours': 0}),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: Stack(alignment: Alignment.center, children: [
                              SizedBox(
                                width: 44,
                                height: 44,
                                child: CircularProgressIndicator(
                                  value: (app.workout / 4).clamp(0.0, 1.0).toDouble(),
                                  strokeWidth: 5,
                                  color: C.green,
                                  backgroundColor: const Color(0xFFE7E7EE),
                                ),
                              ),
                              const Icon(Icons.directions_bike_rounded, size: 18, color: Color(0xFF0E8F6A)),
                            ]),
                          ),
                          const SizedBox(height: 6),
                          Text('Workout time', style: t(12, w: FontWeight.w800)),
                          Text('${fmtNum(app.workout)} Hours Today', style: t(10, color: C.mute)),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  // ---------- water ----------
                  AppCard(
                    onTap: () => app.addWater(1),
                    onLongPress: () => app.addWater(-1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: Row(children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(color: const Color(0xFFE6F4FC), borderRadius: BorderRadius.circular(9)),
                        child: const Icon(Icons.water_drop_rounded, color: C.blue, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text('Drink Water', style: t(12, w: FontWeight.w800)),
                            const Spacer(),
                            Text(level, style: t(10, color: C.mute)),
                          ]),
                          const SizedBox(height: 6),
                          Row(children: [
                            for (var i = 0; i < 8; i++)
                              Expanded(
                                child: Container(
                                  height: 8,
                                  margin: const EdgeInsets.only(right: 3),
                                  decoration: BoxDecoration(
                                    color: i < water ? C.blue : const Color(0xFFE6E6EF),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                          ]),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(color: const Color(0xFFFFE8D3), borderRadius: BorderRadius.circular(10)),
                        child: Text('$water/8', style: t(12, w: FontWeight.w800, color: const Color(0xFFD2701A))),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  // ---------- report ----------
                  AppCard(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportScreen())),
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Row(children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: const Color(0xFFE9E6FB), borderRadius: BorderRadius.circular(13)),
                        child: const Icon(Icons.insights_rounded, color: C.indigo, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text('Progress report', style: t(13, w: FontWeight.w800)),
                            if (now.day >= DateTime(now.year, now.month + 1, 0).day - 2) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: C.pink, borderRadius: BorderRadius.circular(8)),
                                child: Text('Month end', style: t(9, w: FontWeight.w800, color: Colors.white)),
                              ),
                            ],
                          ]),
                          Text('Graphs, any date range & PDF download', style: t(11, color: C.mute)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.mute),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: Text('Tap water to add a glass · long-press to remove · tap workout for +0.5h',
                          textAlign: TextAlign.center, style: t(10, color: C.mute)),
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
}
