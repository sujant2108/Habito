import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../live_health.dart';
import '../theme.dart';
import 'common.dart';

String _commas(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Live step count (phone sensor, or the band through Health Connect).
class StepsCard extends StatelessWidget {
  const StepsCard({super.key});

  Future<void> _allow() async {
    final st = await Permission.activityRecognition.status;
    if (st.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      await live.retrySensor();
    }
  }

  Widget _mini(IconData icon, Color color, String v, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 2),
            Text(v, style: t(13, w: FontWeight.w800)),
            Text(label, style: t(9, color: C.mute)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: live,
      builder: (context, _) {
        final s = live.steps;
        final km = s * 0.00075; // about 75 cm per step
        final kcal = (s * 0.04).round();
        final hr = live.heartRate;
        final showNotice = live.sensorDenied || live.sensorMissing;
        return AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SizedBox(
                width: 74,
                height: 74,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 74,
                    height: 74,
                    child: CircularProgressIndicator(
                      value: (s / kStepGoal).clamp(0.0, 1.0).toDouble(),
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      color: C.orange,
                      backgroundColor: const Color(0xFFFFE8D3),
                    ),
                  ),
                  const Icon(Icons.directions_walk_rounded, size: 26, color: C.orange),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('Steps today', style: t(12, w: FontWeight.w800)),
                    const SizedBox(width: 8),
                    if (live.sensorRunning || live.bandConnected)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFE8F7EE), borderRadius: BorderRadius.circular(8)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 6, height: 6, decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text('Live', style: t(9, w: FontWeight.w800, color: C.green)),
                        ]),
                      ),
                  ]),
                  const SizedBox(height: 2),
                  Text(_commas(s), style: t(28, w: FontWeight.w800).copyWith(height: 1.1)),
                  Text('of ${_commas(kStepGoal)} · ${live.source}', style: t(10, color: C.mute)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _mini(Icons.route_rounded, C.indigo, km.toStringAsFixed(1), 'km'),
              const SizedBox(width: 8),
              _mini(Icons.local_fire_department_rounded, C.pink, '$kcal', 'kcal'),
              const SizedBox(width: 8),
              _mini(Icons.favorite_rounded, C.pink, hr == null ? '-' : '$hr', 'bpm'),
            ]),
            if (showNotice) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                decoration: BoxDecoration(color: const Color(0xFFFFF3E6), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      live.sensorMissing
                          ? 'No step sensor found on this phone. Connect a band in Settings to count steps.'
                          : 'Allow "Physical activity" so Habito can count your steps.',
                      style: t(11, color: const Color(0xFF8A5A1E)),
                    ),
                  ),
                  if (live.sensorDenied) ...[
                    const SizedBox(width: 8),
                    PillButton('Allow', bg: C.indigo, fg: Colors.white, onTap: _allow),
                  ],
                ]),
              ),
            ],
          ]),
        );
      },
    );
  }
}
