import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'util.dart';

final presence = PresenceService();

/// Who is online right now. Every signed-in user who has Habito open is tracked on one
/// Supabase Realtime presence channel (no table needed). Goes offline when the app is
/// closed or sent to the background.
class PresenceService with WidgetsBindingObserver {
  RealtimeChannel? _ch;
  bool _subscribed = false;

  /// Ids of friends/users that are online. Listen to this to redraw green dots.
  final ValueNotifier<Set<String>> online = ValueNotifier<Set<String>>(<String>{});

  bool isOnline(String id) => online.value.contains(id);

  Future<void> start() async {
    await stop();
    try {
      final me = myId;
      WidgetsBinding.instance.addObserver(this);
      final ch = sb.channel('habito-online', opts: RealtimeChannelConfig(key: me));
      _ch = ch;
      ch.onPresenceSync((_) => _sync());
      ch.onPresenceJoin((_) => _sync());
      ch.onPresenceLeave((_) => _sync());
      ch.subscribe((status, _) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          _subscribed = true;
          await _track();
        }
      });
    } catch (_) {}
  }

  Future<void> stop() async {
    WidgetsBinding.instance.removeObserver(this);
    final c = _ch;
    _ch = null;
    _subscribed = false;
    online.value = <String>{};
    if (c != null) {
      try {
        await c.untrack();
        await sb.removeChannel(c);
      } catch (_) {}
    }
  }

  Future<void> _track() async {
    try {
      await _ch?.track({'user': myId, 'at': DateTime.now().toIso8601String()});
    } catch (_) {}
  }

  void _sync() {
    final c = _ch;
    if (c == null) return;
    try {
      final ids = <String>{};
      for (final s in c.presenceState()) {
        ids.add(s.key);
      }
      ids.remove(myId);
      online.value = ids;
    } catch (_) {}
  }

  // online only while the app is in front
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _ch;
    if (c == null || !_subscribed) return;
    if (state == AppLifecycleState.resumed) {
      _track();
    } else if (state == AppLifecycleState.paused) {
      c.untrack().then((_) {}, onError: (_) {});
    }
  }
}

/// "typing..." for one chat. Uses Realtime broadcast (nothing is stored).
/// Friend chat topic: 'typing:u:<id1>:<id2>' (ids sorted), group chat: 'typing:g:<groupId>'.
class TypingChannel {
  final String topic;
  TypingChannel(this.topic);

  /// Ids of the people who are typing right now (never includes me).
  final ValueNotifier<Set<String>> typers = ValueNotifier<Set<String>>(<String>{});

  RealtimeChannel? _ch;
  final Map<String, Timer> _expire = {};
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);

  static String dmTopic(String a, String b) {
    final l = [a, b]..sort();
    return 'typing:u:${l[0]}:${l[1]}';
  }

  void start() {
    try {
      final ch = sb.channel(topic, opts: const RealtimeChannelConfig(self: false));
      _ch = ch;
      ch.onBroadcast(event: 'typing', callback: (p) {
        final d = p['payload'] is Map ? Map<String, dynamic>.from(p['payload'] as Map) : p;
        final who = '${d['user']}';
        if (who.isEmpty || who == myId) return;
        if (d['typing'] == true) {
          _set(who, true);
          _expire[who]?.cancel();
          _expire[who] = Timer(const Duration(seconds: 4), () => _set(who, false));
        } else {
          _expire[who]?.cancel();
          _set(who, false);
        }
      }).subscribe();
    } catch (_) {}
  }

  void _set(String id, bool on) {
    final cur = typers.value;
    if (on == cur.contains(id)) return;
    typers.value = on ? {...cur, id} : ({...cur}..remove(id));
  }

  /// Call on every keystroke; sends at most one event every 2 seconds.
  void ping() {
    final now = DateTime.now();
    if (now.difference(_lastSent) < const Duration(seconds: 2)) return;
    _lastSent = now;
    _send(true);
  }

  /// Call when the message is sent or the box is emptied.
  void stopTyping() {
    _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
    _send(false);
  }

  void _send(bool on) {
    try {
      _ch?.sendBroadcastMessage(event: 'typing', payload: {'user': myId, 'typing': on});
    } catch (_) {}
  }

  Future<void> dispose() async {
    for (final t in _expire.values) {
      t.cancel();
    }
    _expire.clear();
    final c = _ch;
    _ch = null;
    if (c != null) {
      try {
        await sb.removeChannel(c);
      } catch (_) {}
    }
    typers.dispose();
  }
}
