import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../mood.dart';
import '../report_data.dart';
import '../theme.dart';
import 'common.dart';

/// Card with a title, a one-line summary and a chart under it.
class ChartCard extends StatelessWidget {
  final String title, summary;
  final Widget child;
  final double height;
  const ChartCard({super.key, required this.title, required this.summary, required this.child, this.height = 170});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: t(13, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(summary, style: t(11, color: C.mute)),
          const SizedBox(height: 12),
          SizedBox(height: height, child: child),
        ]),
      );
}

FlTitlesData _titles(List<Bucket> b, double maxY, double yInterval, {String suffix = ''}) {
  final step = (b.length / 6).ceil().clamp(1, 1000);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 30,
        interval: yInterval,
        getTitlesWidget: (v, meta) {
          if (v > maxY + 0.01) return const SizedBox.shrink();
          return Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text('${v.round()}$suffix', style: t(9, color: C.mute)),
            ),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.round();
          if ((v - i).abs() > 0.01 || i < 0 || i >= b.length || i % step != 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(b[i].label, style: t(9, color: C.mute)),
          );
        },
      ),
    ),
  );
}

FlGridData _grid(double interval) => FlGridData(
      show: true,
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFEEEDF6), strokeWidth: 1),
    );

Widget _empty() => Center(child: Text('No data for this range', style: t(12, color: C.mute)));

/// Smooth line with a soft fill. [goal] draws a dashed target line.
class TrendLine extends StatelessWidget {
  final List<Bucket> buckets;
  final List<double?> values;
  final double maxY;
  final Color color;
  final double? goal;
  final String suffix;
  const TrendLine({
    super.key,
    required this.buckets,
    required this.values,
    required this.maxY,
    required this.color,
    this.goal,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++)
        if (values[i] != null) FlSpot(i.toDouble(), values[i]!),
    ];
    if (spots.isEmpty) return _empty();
    final interval = maxY / 4;
    return LineChart(LineChartData(
      minX: 0,
      maxX: (buckets.length - 1).clamp(1, 100000).toDouble(),
      minY: 0,
      maxY: maxY,
      gridData: _grid(interval),
      borderData: FlBorderData(show: false),
      titlesData: _titles(buckets, maxY, interval, suffix: suffix),
      extraLinesData: goal == null
          ? null
          : ExtraLinesData(horizontalLines: [
              HorizontalLine(
                y: goal!,
                color: C.green.withValues(alpha: .7),
                strokeWidth: 1.5,
                dashArray: [6, 4],
              ),
            ]),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: spots.length > 2,
          curveSmoothness: .25,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 3,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: spots.length <= 14,
            getDotPainter: (a, b, c, d) =>
                FlDotCirclePainter(radius: 3.5, color: Colors.white, strokeWidth: 2.5, strokeColor: color),
          ),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: .28), color.withValues(alpha: 0)],
            ),
          ),
        ),
      ],
    ));
  }
}

class TrendBars extends StatelessWidget {
  final List<Bucket> buckets;
  final List<double?> values;
  final double maxY;
  final Color color;
  const TrendBars({super.key, required this.buckets, required this.values, required this.maxY, required this.color});

  @override
  Widget build(BuildContext context) {
    if (values.every((v) => v == null || v == 0)) return _empty();
    final interval = maxY / 4;
    final w = buckets.length > 20 ? 6.0 : (buckets.length > 10 ? 10.0 : 16.0);
    return BarChart(BarChartData(
      maxY: maxY,
      minY: 0,
      alignment: BarChartAlignment.spaceAround,
      gridData: _grid(interval),
      borderData: FlBorderData(show: false),
      titlesData: _titles(buckets, maxY, interval),
      barGroups: [
        for (var i = 0; i < values.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: (values[i] ?? 0).clamp(0, maxY).toDouble(),
              color: color,
              width: w,
              borderRadius: BorderRadius.circular(w / 2.5),
              backDrawRodData: BackgroundBarChartRodData(show: true, toY: maxY, color: const Color(0xFFF1F0F8)),
            ),
          ]),
      ],
    ));
  }
}

/// Donut of how many days the user felt each mood, with a legend.
class MoodDonut extends StatelessWidget {
  final Map<String, int> counts;
  const MoodDonut({super.key, required this.counts});

  @override
  Widget build(BuildContext context) {
    final items = [for (final m in kMoods) if ((counts[m.key] ?? 0) > 0) m];
    if (items.isEmpty) {
      return Center(
        child: Text('Pick a mood on Home each day to see this chart', style: t(12, color: C.mute), textAlign: TextAlign.center),
      );
    }
    final total = items.fold<int>(0, (s, m) => s + counts[m.key]!);
    return Row(children: [
      SizedBox(
        width: 140,
        height: 140,
        child: PieChart(PieChartData(
          sectionsSpace: 3,
          centerSpaceRadius: 36,
          sections: [
            for (final m in items)
              PieChartSectionData(
                value: counts[m.key]!.toDouble(),
                color: m.color,
                radius: 26,
                showTitle: false,
              ),
          ],
        )),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final m in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: m.color, shape: BoxShape.circle),
                  child: Center(child: Text(m.emoji, style: const TextStyle(fontSize: 14))),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(m.label, style: t(12, w: FontWeight.w700))),
                Text('${counts[m.key]} d  ·  ${(counts[m.key]! / total * 100).round()}%', style: t(11, color: C.mute)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}
