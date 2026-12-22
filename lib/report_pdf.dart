import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'mood.dart';
import 'report_data.dart';
import 'util.dart';

final _indigo = PdfColor.fromHex('#4B4FC4');
final _purple = PdfColor.fromHex('#8D7BE8');
final _ink = PdfColor.fromHex('#2B2B3A');
final _mute = PdfColor.fromHex('#7D7D92');
final _soft = PdfColor.fromHex('#F6F5FB');
final _line = PdfColor.fromHex('#E6E4F2');
final _pink = PdfColor.fromHex('#FF5D7A');
final _orange = PdfColor.fromHex('#F5921E');
final _blue = PdfColor.fromHex('#19B5F0');
final _green = PdfColor.fromHex('#22A559');

const _moodHex = {
  'happy': '#FFE08A',
  'calm': '#CFEFDF',
  'energetic': '#FFD2A8',
  'tired': '#D9DDF7',
  'stressed': '#FFD2D9',
  'sad': '#D6E6F8',
};

/// The default PDF font has no emoji or Indian scripts, so keep to plain letters.
String _c(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r == 0xB7) {
      b.write('-');
    } else if (r >= 32 && r <= 0x24F) {
      b.writeCharCode(r);
    }
  }
  return b.toString().trim();
}

pw.TextStyle _ts(double size, {bool bold = false, PdfColor? color}) =>
    pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color ?? _ink);

String _n1(double v) => fmtNum(double.parse(v.toStringAsFixed(1)));

/// Builds the report as a PDF (A4) and returns its bytes.
Future<Uint8List> buildReportPdf(ReportData d, String userName) async {
  pw.ThemeData theme;
  try {
    theme = pw.ThemeData.withFont(
      base: await PdfGoogleFonts.nunitoRegular(),
      bold: await PdfGoogleFonts.nunitoBold(),
    );
  } catch (_) {
    theme = pw.ThemeData.base(); // offline: built-in font
  }
  final name = _c(userName).isEmpty ? 'Friend' : _c(userName);
  final b = d.buckets;
  final doc = pw.Document(theme: theme, title: 'Habito ${d.title} ${d.rangeText}', author: 'Habito');

  pw.Widget statBox(String value, String label) => pw.Container(
        width: 122,
        padding: const pw.EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(10)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(value, style: _ts(15, bold: true, color: _indigo)),
          pw.SizedBox(height: 2),
          pw.Text(label, style: _ts(8, color: _mute)),
        ]),
      );

  pw.Widget bars(List<double?> v, double maxV, PdfColor color) {
    const h = 78.0;
    pw.Widget lab(String s) => pw.Text(s, style: _ts(7, color: _mute));
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Container(
        height: h,
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _line, width: .8))),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          for (final x in v)
            pw.Expanded(
              child: (x == null || x <= 0)
                  ? pw.SizedBox()
                  : pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: .8),
                      child: pw.Container(
                        height: math.max(2.0, (x / maxV).clamp(0.0, 1.0) * h),
                        decoration: pw.BoxDecoration(color: color, borderRadius: pw.BorderRadius.circular(2)),
                      ),
                    ),
            ),
        ]),
      ),
      pw.SizedBox(height: 3),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        lab(b.first.label),
        if (b.length > 2) lab(b[b.length ~/ 2].label),
        lab(b.last.label),
      ]),
    ]);
  }

  pw.Widget chartBox(String title, String sub, pw.Widget chart) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(11),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(12)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(title, style: _ts(10, bold: true)),
            pw.Text(sub, style: _ts(8, color: _mute)),
            pw.SizedBox(height: 8),
            chart,
          ]),
        ),
      );

  pw.Widget sectionTitle(String s) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
        child: pw.Text(s, style: _ts(13, bold: true, color: _indigo)),
      );

  pw.Widget cell(String s, {bool head = false, bool right = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(s,
            textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
            style: _ts(8.5, bold: head, color: head ? PdfColors.white : _ink)),
      );

  final pcts = [for (final x in b) x.pct];
  final sleeps = [for (final x in b) x.sleep];
  final waters = [for (final x in b) x.water];
  final works = [for (final x in b) x.workout];
  final workMax = math.max(2.0, works.fold<double>(0, math.max));
  final sleepMax = math.max(10.0, sleeps.fold<double>(0, (m, x) => math.max(m, x ?? 0)).ceilToDouble());
  final per = d.bucketSize == 1 ? 'day' : (d.bucketSize == 7 ? 'week' : 'month');

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 34),
    footer: (ctx) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('Habito  -  generated ${fmtDate(DateTime.now())}', style: _ts(8, color: _mute)),
        pw.Text('Page ${ctx.pageNumber} / ${ctx.pagesCount}', style: _ts(8, color: _mute)),
      ]),
    ),
    build: (ctx) => [
      // ---------- header ----------
      pw.Container(
        padding: const pw.EdgeInsets.all(18),
        decoration: pw.BoxDecoration(color: _indigo, borderRadius: pw.BorderRadius.circular(16)),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Habito', style: _ts(12, bold: true, color: PdfColors.white)),
              pw.SizedBox(height: 6),
              pw.Text(d.title, style: _ts(22, bold: true, color: PdfColors.white)),
              pw.SizedBox(height: 2),
              pw.Text(d.rangeText, style: _ts(11, color: PdfColors.white)),
              pw.SizedBox(height: 2),
              pw.Text('Prepared for $name', style: _ts(9, color: PdfColors.white)),
            ]),
          ),
          pw.Container(
            width: 76,
            height: 76,
            decoration: const pw.BoxDecoration(shape: pw.BoxShape.circle, color: PdfColors.white),
            child: pw.Column(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
              pw.Text('${d.score.round()}', style: _ts(24, bold: true, color: _indigo)),
              pw.Text(d.grade, style: _ts(8, bold: true, color: _mute)),
            ]),
          ),
        ]),
      ),
      pw.SizedBox(height: 12),

      // ---------- numbers ----------
      pw.Wrap(spacing: 8, runSpacing: 8, children: [
        statBox('${d.habitsDone} / ${d.habitsPlanned}', 'Habits completed'),
        statBox('${d.avgPct.round()}%', 'Average completion'),
        statBox('${d.perfectDays}', 'Perfect days'),
        statBox('${d.bestStreak} d', 'Longest streak'),
        statBox(d.sleepDays == 0 ? '-' : '${_n1(d.avgSleep)} h', 'Average sleep'),
        statBox(d.waterDays == 0 ? '-' : _n1(d.avgWater), 'Water glasses / day'),
        statBox('${_n1(d.workoutHours)} h', 'Workout time'),
        statBox('${_n1(d.km)} km', 'Distance (${d.workoutDays} active days)'),
      ]),

      // ---------- charts ----------
      sectionTitle('Trends'),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        chartBox('Habit completion', 'Average per $per, 0-100%', bars(pcts, 100, _purple)),
        pw.SizedBox(width: 12),
        chartBox('Sleep', d.sleepDays == 0 ? 'No sleep logged' : 'Average ${_n1(d.avgSleep)} h (aim 7-9 h)',
            bars(sleeps, sleepMax, _indigo)),
      ]),
      pw.SizedBox(height: 12),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        chartBox('Water', d.waterDays == 0 ? 'No water logged' : 'Average ${_n1(d.avgWater)} glasses (aim 8)',
            bars(waters, 8, _blue)),
        pw.SizedBox(width: 12),
        chartBox('Workout', 'Total ${_n1(d.workoutHours)} h, ${_n1(d.km)} km', bars(works, workMax, _green)),
      ]),

      // ---------- insights ----------
      sectionTitle('What your numbers say'),
      for (final s in d.insights)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(
              width: 5,
              height: 5,
              margin: const pw.EdgeInsets.only(top: 4, right: 7),
              decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, color: _pink),
            ),
            pw.Expanded(child: pw.Text(_c(s), style: _ts(10))),
          ]),
        ),

      // ---------- habits + mood ----------
      if (d.topHabits.isNotEmpty) ...[
        sectionTitle('Most completed habits'),
        for (final h in d.topHabits)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Row(children: [
              pw.SizedBox(width: 150, child: pw.Text(_c(h.title).isEmpty ? 'Habit' : _c(h.title), style: _ts(10))),
              pw.Expanded(
                child: pw.Stack(children: [
                  pw.Container(height: 8, decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(4))),
                  pw.Container(
                    height: 8,
                    width: 300 * (h.count / d.topHabits.first.count),
                    decoration: pw.BoxDecoration(color: _orange, borderRadius: pw.BorderRadius.circular(4)),
                  ),
                ]),
              ),
              pw.SizedBox(width: 8),
              pw.SizedBox(width: 40, child: pw.Text('${h.count} x', textAlign: pw.TextAlign.right, style: _ts(9, bold: true))),
            ]),
          ),
      ],
      if (d.moodCounts.isNotEmpty) ...[
        sectionTitle('Mood'),
        pw.Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in kMoods)
            if ((d.moodCounts[m.key] ?? 0) > 0)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex(_moodHex[m.key]!), borderRadius: pw.BorderRadius.circular(12)),
                child: pw.Text('${m.label}: ${d.moodCounts[m.key]} day${d.moodCounts[m.key] == 1 ? '' : 's'}',
                    style: _ts(9.5, bold: true)),
              ),
        ]),
      ],

      // ---------- table ----------
      sectionTitle(d.bucketSize == 1 ? 'Day by day' : (d.bucketSize == 7 ? 'Week by week' : 'Month by month')),
      pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(2.4),
          1: pw.FlexColumnWidth(1.4),
          2: pw.FlexColumnWidth(1.4),
          3: pw.FlexColumnWidth(1.2),
          4: pw.FlexColumnWidth(1.2),
          5: pw.FlexColumnWidth(1.3),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _indigo),
            children: [
              cell(d.bucketSize == 1 ? 'Date' : 'Period', head: true),
              cell('Habits done', head: true, right: true),
              cell('Completion', head: true, right: true),
              cell('Sleep', head: true, right: true),
              cell('Water', head: true, right: true),
              cell('Workout', head: true, right: true),
            ],
          ),
          for (var i = 0; i < b.length; i++)
            pw.TableRow(
              decoration: pw.BoxDecoration(color: i.isEven ? PdfColors.white : _soft),
              children: [
                cell(b[i].start == b[i].end ? fmtDay(b[i].start) : '${fmtShort(b[i].start)} - ${fmtShort(b[i].end)}'),
                cell('${b[i].done}', right: true),
                cell(b[i].pct == null ? '-' : '${b[i].pct!.round()}%', right: true),
                cell(b[i].sleep == null ? '-' : '${_n1(b[i].sleep!)} h', right: true),
                cell(b[i].water == null ? '-' : _n1(b[i].water!), right: true),
                cell(b[i].workout > 0 ? '${_n1(b[i].workout)} h' : '-', right: true),
              ],
            ),
        ],
      ),
      pw.SizedBox(height: 14),
      pw.Text(
        'How the score works: 60% habit completion, 15% sleep (against 8 h), 15% water (against 8 glasses) and '
        '10% activity. Parts with no data are left out. This report is a personal guide, not medical advice.',
        style: _ts(8, color: _mute),
      ),
    ],
  ));
  return doc.save();
}
