import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../app_state.dart';
import '../mood.dart';
import '../report_data.dart';
import '../report_pdf.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/mascot.dart';
import '../widgets/report_charts.dart';

/// Graphs + summary for any date range, with a PDF download (month-end report included).
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _from, _to;
  ReportData? _data;
  bool _loading = true, _pdfBusy = false;
  String? _error;
  int _req = 0;

  DateTime get _today => dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    final n = _today;
    _from = DateTime(n.year, n.month, 1);
    _to = n;
    _load();
  }

  Future<void> _load() async {
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await loadReport(_from, _to);
      if (!mounted || id != _req) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _req) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  void _setRange(DateTime a, DateTime b) {
    a = dateOnly(a);
    b = dateOnly(b);
    if (b.isAfter(_today)) b = _today;
    if (a.isAfter(b)) a = b;
    if (b.difference(a).inDays > 365) {
      a = b.subtract(const Duration(days: 365));
      toast(context, 'Reports can cover up to one year');
    }
    _from = a;
    _to = b;
    _load();
  }

  Future<void> _pick(bool isFrom) async {
    final now = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      helpText: isFrom ? 'Start date' : 'End date',
    );
    if (picked == null) return;
    if (isFrom) {
      _setRange(picked, _to.isBefore(picked) ? picked : _to);
    } else {
      _setRange(_from.isAfter(picked) ? picked : _from, picked);
    }
  }

  List<(String, DateTime, DateTime)> get _presets {
    final n = _today;
    final lastMonthEnd = DateTime(n.year, n.month, 0);
    return [
      ('This week', n.subtract(Duration(days: n.weekday - 1)), n),
      ('Last 7 days', n.subtract(const Duration(days: 6)), n),
      ('This month', DateTime(n.year, n.month, 1), n),
      ('Last month', DateTime(lastMonthEnd.year, lastMonthEnd.month, 1), lastMonthEnd),
      ('Last 30 days', n.subtract(const Duration(days: 29)), n),
    ];
  }

  Future<void> _download() async {
    final d = _data;
    if (d == null || _pdfBusy) return;
    setState(() => _pdfBusy = true);
    try {
      final bytes = await buildReportPdf(d, app.name);
      final tag = d.isFullMonth
          ? '${d.from.year}-${d.from.month.toString().padLeft(2, '0')}'
          : '${ymd(d.from)}_to_${ymd(d.to)}';
      await Printing.sharePdf(bytes: bytes, filename: 'Habito_Report_$tag.pdf');
    } catch (e) {
      if (mounted) toast(context, 'Could not make the PDF: ${errText(e)}');
    }
    if (mounted) setState(() => _pdfBusy = false);
  }

  // ---------------------------------------------------------------- UI

  Widget _dateBox(String label, DateTime d, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              const Icon(Icons.calendar_month_rounded, size: 18, color: C.indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: t(10, color: C.mute)),
                  Text(fmtDate(d), style: t(12, w: FontWeight.w800)),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _rangeCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Date range', style: t(13, w: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(children: [
          _dateBox('From', _from, () => _pick(true)),
          const SizedBox(width: 10),
          _dateBox('To', _to, () => _pick(false)),
        ]),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final p in _presets)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => _setRange(p.$2, p.$3),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: (_from == p.$2 && _to == p.$3) ? C.indigo : C.field,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(p.$1,
                        style: t(11,
                            w: FontWeight.w700,
                            color: (_from == p.$2 && _to == p.$3) ? Colors.white : C.ink)),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _scoreCard(ReportData d) {
    return Container(
      height: 128,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(colors: [Color(0xFF3F48B8), Color(0xFF5560D6)]),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        const Positioned(right: -6, bottom: -8, child: Bear(size: 96, purple: true)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 100, 14),
          child: Row(children: [
            SizedBox(
              width: 82,
              height: 82,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 82,
                  height: 82,
                  child: CircularProgressIndicator(
                    value: (d.score / 100).clamp(0.0, 1.0).toDouble(),
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    color: C.orange,
                    backgroundColor: Colors.white.withValues(alpha: .25),
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${d.score.round()}', style: t(24, w: FontWeight.w800, color: Colors.white).copyWith(height: 1)),
                  Text('/ 100', style: t(9, color: Colors.white.withValues(alpha: .8))),
                ]),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.grade, style: t(17, w: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 2),
                Text('${d.avgPct.round()}% of habits done', style: t(11, w: FontWeight.w700, color: Colors.white)),
                if (d.prevAvgPct != null)
                  Text(
                    () {
                      final x = (d.avgPct - d.prevAvgPct!).round();
                      return x == 0 ? 'Same as before' : '${x > 0 ? '+' : ''}$x vs previous ${d.spanDays} days';
                    }(),
                    style: t(10, color: Colors.white.withValues(alpha: .85)),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _tile(IconData icon, Color color, String value, String label) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: 6),
            Text(value, style: t(16, w: FontWeight.w800)),
            Text(label, textAlign: TextAlign.center, style: t(10, color: C.mute)),
          ]),
        ),
      );

  String _n1(double v) => fmtNum(double.parse(v.toStringAsFixed(1)));

  Widget _body(ReportData d) {
    final b = d.buckets;
    final per = d.bucketSize == 1 ? 'day' : (d.bucketSize == 7 ? 'week' : 'month');
    final sleeps = [for (final x in b) x.sleep];
    final sleepMax = [10.0, ...sleeps.whereType<double>().map((e) => e.ceilToDouble() + 1)].reduce((a, c) => a > c ? a : c);
    final workMax = [2.0, ...b.map((e) => e.workout.ceilToDouble())].reduce((a, c) => a > c ? a : c);
    final m = moodByKey(d.topMood);

    if (!d.hasData) {
      return Padding(
        padding: const EdgeInsets.only(top: 30),
        child: AppCard(
          child: Column(children: [
            const Text('📊', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 6),
            Text('No data in this range', style: t(15, w: FontWeight.w800)),
            Text('Tick habits on Home, then check back here.\nTry another date range above.',
                textAlign: TextAlign.center, style: t(12, color: C.mute)),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _scoreCard(d),
      const SizedBox(height: 10),
      Row(children: [
        _tile(Icons.check_circle_rounded, C.green, '${d.habitsDone}', 'Habits done'),
        const SizedBox(width: 10),
        _tile(Icons.local_fire_department_rounded, C.pink, '${d.bestStreak} d', 'Best streak'),
        const SizedBox(width: 10),
        _tile(Icons.star_rounded, C.orange, '${d.perfectDays}', 'Perfect days'),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _tile(Icons.bedtime_rounded, C.indigo, d.sleepDays == 0 ? '-' : '${_n1(d.avgSleep)} h', 'Avg sleep'),
        const SizedBox(width: 10),
        _tile(Icons.water_drop_rounded, C.blue, d.waterDays == 0 ? '-' : _n1(d.avgWater), 'Water / day'),
        const SizedBox(width: 10),
        _tile(Icons.directions_bike_rounded, const Color(0xFF0E8F6A), '${_n1(d.workoutHours)} h', 'Workout'),
      ]),
      const SizedBox(height: 14),
      ChartCard(
        title: 'Habit completion',
        summary: 'Average per $per · ${d.avgPct.round()}% overall',
        child: TrendLine(buckets: b, values: [for (final x in b) x.pct], maxY: 100, color: C.indigo, suffix: '%'),
      ),
      const SizedBox(height: 10),
      ChartCard(
        title: 'Sleep',
        summary: d.sleepDays == 0
            ? 'No sleep logged yet'
            : 'Average ${_n1(d.avgSleep)} h · green line = 8 h',
        child: TrendLine(buckets: b, values: sleeps, maxY: sleepMax, color: C.purpleTop, goal: 8, suffix: 'h'),
      ),
      const SizedBox(height: 10),
      ChartCard(
        title: 'Water',
        summary: d.waterDays == 0 ? 'No water logged yet' : 'Average ${_n1(d.avgWater)} glasses · aim for 8',
        child: TrendBars(buckets: b, values: [for (final x in b) x.water], maxY: 8, color: C.blue),
      ),
      const SizedBox(height: 10),
      ChartCard(
        title: 'Workout',
        summary: '${_n1(d.workoutHours)} h total · ${_n1(d.km)} km · ${d.workoutDays} active days',
        child: TrendBars(buckets: b, values: [for (final x in b) x.workout], maxY: workMax, color: C.green),
      ),
      const SizedBox(height: 10),
      ChartCard(
        title: 'Mood',
        summary: m == null ? 'No moods saved in this range' : 'Most often ${m.label.toLowerCase()} ${m.emoji}',
        height: 150,
        child: MoodDonut(counts: d.moodCounts),
      ),
      if (d.topHabits.isNotEmpty) ...[
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Most completed habits', style: t(13, w: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final h in d.topHabits)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
                    child: Center(child: Text(h.icon, style: const TextStyle(fontSize: 16))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(h.title, style: t(12, w: FontWeight.w700)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: h.count / d.topHabits.first.count,
                          minHeight: 6,
                          color: C.orange,
                          backgroundColor: const Color(0xFFF1F0F8),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Text('${h.count}×', style: t(12, w: FontWeight.w800)),
                ]),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      AppCard(
        color: const Color(0xFFF1EEFE),
        shadow: false,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('💡', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text('What your numbers say', style: t(13, w: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          for (final s in d.insights)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 6, right: 8),
                  decoration: const BoxDecoration(color: C.indigo, shape: BoxShape.circle),
                ),
                Expanded(child: Text(s, style: t(12, color: const Color(0xFF444455)))),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 4),
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          'Score = 60% habit completion + 15% sleep (vs 8 h) + 15% water (vs 8 glasses) + 10% activity.',
          textAlign: TextAlign.center,
          style: t(10, color: C.mute),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8678E4), Color(0xFFA99BEF), Color(0xFFF7F5FD)],
            stops: [0.0, 0.25, 0.5],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(children: [
                RoundBtn(Icons.arrow_back_rounded, () => Navigator.pop(context), label: 'Back'),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(d?.title ?? 'Progress Report', style: t(18, w: FontWeight.w800, color: Colors.white)),
                ),
                RoundBtn(Icons.picture_as_pdf_rounded, _download, label: 'Download PDF'),
              ]),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  children: [
                    _rangeCard(),
                    const SizedBox(height: 12),
                    if (_error != null)
                      AppCard(color: const Color(0xFFFFEEF0), child: Text(_error!, style: t(12, color: C.pink))),
                    if (_loading && d == null)
                      const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
                    else if (d != null) ...[
                      Opacity(opacity: _loading ? .45 : 1, child: _body(d)),
                      const SizedBox(height: 10),
                      if (d.hasData)
                        GestureDetector(
                          onTap: _pdfBusy ? null : _download,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            decoration: BoxDecoration(color: C.indigo, borderRadius: BorderRadius.circular(18)),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              if (_pdfBusy)
                                const SizedBox(
                                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                              else
                                const Icon(Icons.download_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 10),
                              Text(_pdfBusy ? 'Making your PDF…' : 'Download ${d.isFullMonth ? 'month' : 'range'} report (PDF)',
                                  style: t(13, w: FontWeight.w800, color: Colors.white)),
                            ]),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
