import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../live_health.dart';
import '../theme.dart';
import '../util.dart';
import 'common.dart';

const _brands = <(String, String)>[
  ('Mi Fitness', 'com.xiaomi.wearable'),
  ('Zepp Life', 'com.xiaomi.hm.health'),
  ('Zepp', 'com.huami.watch.hmwatchmanager'),
  ('Fitbit', 'com.fitbit.FitbitMobile'),
  ('Samsung Health', 'com.sec.android.app.shealth'),
  ('Garmin Connect', 'com.garmin.android.apps.connectmobile'),
];

String _ago(DateTime? d) {
  if (d == null) return '-';
  final x = DateTime.now().difference(d);
  if (x.inSeconds < 60) return 'just now';
  if (x.inMinutes < 60) return '${x.inMinutes} min ago';
  if (x.inHours < 24) return '${x.inHours} h ago';
  return '${x.inDays} d ago';
}

/// Connect a real band: install its app, share data to Health Connect, read it here.
class BandCard extends StatelessWidget {
  const BandCard({super.key});

  Future<void> _open(BuildContext context, String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) toast(context, 'Could not open the Play Store');
    } catch (_) {
      if (context.mounted) toast(context, 'Could not open the Play Store');
    }
  }

  Future<void> _connect(BuildContext context) async {
    final msg = await live.connectBand();
    if (context.mounted && msg != null) toast(context, msg);
  }

  Widget _step(String n, String title, String body, {Widget? extra}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(color: Color(0xFFE9E6FB), shape: BoxShape.circle),
            child: Center(child: Text(n, style: t(12, w: FontWeight.w800, color: C.indigo))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t(13, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(body, style: t(11, color: C.mute)),
              if (extra != null) ...[const SizedBox(height: 8), extra],
            ]),
          ),
        ]),
      );

  Widget _stat(String v, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(v, style: t(15, w: FontWeight.w800)),
            Text(label, style: t(10, color: C.mute)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: live,
      builder: (context, _) {
        final on = live.bandConnected;
        return AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: const Color(0xFFF1F0FB), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.watch_rounded, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Health band', style: t(14, w: FontWeight.w800)),
                  Text(on ? 'Connected through Health Connect' : 'Not connected',
                      style: t(11, color: on ? C.green : C.mute)),
                ]),
              ),
            ]),
            if (!on) ...[
              _step('1', "Install your band's app", 'The app that came with your band. Tap yours:',
                  extra: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final b in _brands)
                      GestureDetector(
                        onTap: () => _open(context, 'https://play.google.com/store/apps/details?id=${b.$2}'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(12)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.download_rounded, size: 14, color: C.indigo),
                            const SizedBox(width: 5),
                            Text(b.$1, style: t(11, w: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    GestureDetector(
                      onTap: () => _open(context, 'https://play.google.com/store/search?q=smart%20band%20app&c=apps'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(12)),
                        child: Text('Other band…', style: t(11, w: FontWeight.w700)),
                      ),
                    ),
                  ])),
              _step('2', 'Pair the band and turn on sharing',
                  'Pair it in that app, then switch on "Health Connect" (data sharing) in its settings.'),
              _step('3', 'Connect here', 'Habito asks for permission to read steps and heart rate only.',
                  extra: PillButton(
                    live.bandBusy ? 'Connecting…' : 'Connect Health Connect',
                    bg: C.indigo,
                    fg: Colors.white,
                    onTap: live.bandBusy ? null : () => _connect(context),
                  )),
            ] else ...[
              const SizedBox(height: 12),
              Row(children: [
                _stat(live.heartRate == null ? '-' : '${live.heartRate}', 'Heart rate (bpm)'),
                _stat('${live.bandSteps}', 'Band steps'),
                _stat(_ago(live.lastSync), 'Last sync'),
              ]),
              if (live.heartAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Heart rate measured ${_ago(live.heartAt)}', style: t(10, color: C.mute)),
                ),
              if (live.bandMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(live.bandMessage!, style: t(11, color: C.pink)),
                ),
              const SizedBox(height: 10),
              Row(children: [
                PillButton('Refresh now', bg: C.lav, fg: C.ink, onTap: live.refreshBand),
                const SizedBox(width: 8),
                PillButton('Disconnect', bg: C.lav, fg: C.pink, onTap: live.disconnectBand),
              ]),
              const SizedBox(height: 8),
              Text(
                'Your band sends data every few minutes, so this is near real time. '
                'A connected band earns verified (+20) challenge points.',
                style: t(10, color: C.mute),
              ),
            ],
          ]),
        );
      },
    );
  }
}
