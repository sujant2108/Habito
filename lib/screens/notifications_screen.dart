import 'package:flutter/material.dart';

import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';

/// Bell screen: "You completed ...", "You joined ..." etc.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await sb
          .from('notifications')
          .select()
          .eq('user_id', myId)
          .order('created_at', ascending: false)
          .limit(100);
      _items = List<Map<String, dynamic>>.from(r);
      _error = null;
      // opening the screen marks everything as read
      await sb.from('notifications').update({'read': true}).eq('user_id', myId).eq('read', false);
    } catch (e) {
      _error = errText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _clear() async {
    try {
      await sb.from('notifications').delete().eq('user_id', myId);
      if (mounted) setState(() => _items = []);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  String _icon(String kind) => switch (kind) {
        'habit' => '✅',
        'challenge_join' => '🏆',
        'challenge_log' => '🔥',
        'challenge_win' => '🏆',
        'report' => '🚩',
        'removed' => '⛔',
        'mood' => '😊',
        _ => '🔔',
      };

  String _ago(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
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
                Text('Notifications', style: t(18, w: FontWeight.w800, color: Colors.white)),
                const Spacer(),
                if (_items.isNotEmpty)
                  PillButton('Clear all', bg: Colors.white.withValues(alpha: .85), fg: C.indigo, onTap: _clear),
              ]),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 30),
                        children: [
                          if (_error != null)
                            AppCard(
                              color: const Color(0xFFFFEEF0),
                              child: Text(_error!, style: t(12, color: C.pink)),
                            ),
                          if (_error == null && _items.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 70),
                              child: Column(children: [
                                const Text('🔔', style: TextStyle(fontSize: 46)),
                                const SizedBox(height: 8),
                                Text('Nothing yet', style: t(16, w: FontWeight.w800)),
                                Text('Complete a habit or join a challenge\nand it will show up here.',
                                    textAlign: TextAlign.center, style: t(12, color: C.mute)),
                              ]),
                            ),
                          for (final n in _items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AppCard(
                                padding: const EdgeInsets.all(12),
                                child: Row(children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFF1F0FB), borderRadius: BorderRadius.circular(14)),
                                    child: Center(
                                        child: Text(_icon('${n['kind']}'), style: const TextStyle(fontSize: 21))),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('${n['title']}', style: t(13, w: FontWeight.w800)),
                                      if ('${n['body'] ?? ''}'.isNotEmpty)
                                        Text('${n['body']}', style: t(11, color: C.mute)),
                                    ]),
                                  ),
                                  Text(_ago('${n['created_at']}'), style: t(10, color: C.mute)),
                                ]),
                              ),
                            ),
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
