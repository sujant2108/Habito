import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_state.dart';
import 'reminders.dart';
import 'sound_prefs.dart';
import 'util.dart';

final chatNotifier = ChatNotifier();

/// Shows a phone notification when a friend or group message arrives while Habito is running
/// (open, or in the background). Uses Supabase Realtime, so it needs no extra server.
class ChatNotifier {
  RealtimeChannel? _ch;
  RealtimeChannel? _nch; // app notifications (e.g. you won a challenge)
  /// 'u:<friendId>' or 'g:<groupId>' while that chat is open on screen (no alert for it).
  String? open;
  bool _asked = false;
  final Map<String, String> _friends = {};
  final Map<String, String> _groups = {};
  final Map<String, Map<String, String>> _members = {};

  Future<void> start() async {
    await stop();
    await SoundPrefs.load();
    _startAppAlerts(); // challenge wins etc. - not affected by the chat mute
    if (!SoundPrefs.chatAlerts) return;
    try {
      if (!_asked && !await reminders.notificationsAllowed()) {
        _asked = true;
        await reminders.askPermission();
      }
      final me = myId;
      _ch = sb
          .channel('habito-chat-alerts')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'receiver', value: me),
            callback: (p) => _onDm(p.newRecord),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'group_messages', // only rows of groups you are in reach you (row level security)
            callback: (p) => _onGroup(p.newRecord),
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> stop() async {
    final c = _ch;
    _ch = null;
    final n = _nch;
    _nch = null;
    for (final x in [c, n]) {
      if (x != null) {
        try {
          await sb.removeChannel(x);
        } catch (_) {}
      }
    }
  }

  /// Phone alert + bell badge when a new row lands in your notifications
  /// (needs update_6.sql, which adds the table to Realtime).
  void _startAppAlerts() {
    try {
      _nch = sb
          .channel('habito-app-alerts')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: myId),
            callback: (p) => _onAppNotification(p.newRecord),
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> _onAppNotification(Map<String, dynamic> n) async {
    try {
      app.refreshUnread(); // bell badge
      if ('${n['kind']}' == 'challenge_win') {
        await reminders.showAlert(key: 'win:${n['id']}', title: '${n['title']}', body: '${n['body'] ?? ''}');
      }
    } catch (_) {}
  }

  Future<void> _onDm(Map<String, dynamic> m) async {
    try {
      final from = '${m['sender']}';
      if (from == myId || open == 'u:$from' || SoundPrefs.isMuted('u:$from')) return;
      if (!_friends.containsKey(from)) {
        final r = await sb.rpc('my_friends') as List;
        for (final f in r) {
          _friends['${f['id']}'] = '${f['name']}';
        }
      }
      await reminders.showChat(key: 'u:$from', title: _friends[from] ?? 'New message', body: '${m['body']}');
    } catch (_) {}
  }

  Future<void> _onGroup(Map<String, dynamic> m) async {
    try {
      final gid = '${m['group_id']}';
      final from = '${m['sender']}';
      if (from == myId || open == 'g:$gid' || SoundPrefs.isMuted('g:$gid')) return;
      final gr = await sb.rpc('my_groups') as List; // fresh every time, so a renamed group shows its new name
      for (final g in gr) {
        _groups['${g['id']}'] = '${g['name']}';
      }
      if (_members[gid]?.containsKey(from) != true) {
        final r = await sb.rpc('group_member_list', params: {'p_group': gid}) as List;
        _members[gid] = {for (final x in r) '${x['id']}': '${x['name']}'};
      }
      final who = _members[gid]?[from] ?? 'Someone';
      await reminders.showChat(key: 'g:$gid', title: _groups[gid] ?? 'Group', body: '$who: ${m['body']}');
    } catch (_) {}
  }
}
