import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

/// 1) Upload version.json (see website/version.json) to your website and put its link here.
const kVersionUrl = 'https://YOUR-WEBSITE.com/version.json';

/// 2) Fallback page where people download / install the app (used if version.json has no "url").
const kDownloadUrl = 'https://YOUR-WEBSITE.com/';

/// Checks your website for a newer app build and shows an "Update now" popup.
///
/// version.json:
///   { "latest_build": 2,          <- the number after + in pubspec.yaml (version: 1.0.1+2)
///     "version": "1.0.1",         <- text shown to the user
///     "min_build": 1,             <- builds older than this MUST update (popup cannot be closed)
///     "notes": "Chat edit, online dot, typing...",
///     "url": "https://YOUR-WEBSITE.com/" }
class UpdateChecker {
  static bool _busy = false;
  static int _skipped = 0; // build the user tapped "Later" on (until the app is restarted)

  static Future<void> check(BuildContext context) async {
    if (_busy || kVersionUrl.contains('YOUR-WEBSITE')) return; // not set up yet
    _busy = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final mine = int.tryParse(info.buildNumber) ?? 0;

      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req = await client
          .getUrl(Uri.parse('$kVersionUrl?t=${DateTime.now().millisecondsSinceEpoch}')) // skip caches
          .timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final body = await res.transform(utf8.decoder).join();
      client.close();
      final d = jsonDecode(body) as Map<String, dynamic>;

      final latest = (d['latest_build'] as num?)?.toInt() ?? 0;
      final minBuild = (d['min_build'] as num?)?.toInt() ?? 0;
      if (latest <= mine) return;
      final must = mine < minBuild;
      if (!must && _skipped == latest) return;
      if (!context.mounted) return;

      final url = (d['url'] ?? kDownloadUrl).toString();
      final notes = (d['notes'] ?? '').toString();
      final ver = (d['version'] ?? '').toString();

      final go = await showDialog<bool>(
        context: context,
        barrierDismissible: !must,
        builder: (ctx) => PopScope(
          canPop: !must,
          child: AlertDialog(
            title: Row(children: [
              const Text('🚀 ', style: TextStyle(fontSize: 20)),
              Expanded(child: Text('Update available', style: t(16, w: FontWeight.w800))),
            ]),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                must
                    ? 'This version is too old. Please update Habito to keep using it.'
                    : 'A new version of Habito${ver.isEmpty ? '' : ' ($ver)'} is ready.',
                style: t(13),
              ),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text("What's new", style: t(12, w: FontWeight.w800, color: C.mute)),
                const SizedBox(height: 2),
                Text(notes, style: t(12)),
              ],
            ]),
            actions: [
              if (!must) TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Update now', style: t(13, w: FontWeight.w800, color: C.indigo)),
              ),
            ],
          ),
        ),
      );

      if (go == true) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        _skipped = latest;
      }
    } catch (_) {
      // no internet / bad json: stay silent, try again next time
    } finally {
      _busy = false;
    }
  }
}
