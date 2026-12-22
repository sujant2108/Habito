import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../chat_notifier.dart';
import '../presence.dart';
import '../sound_prefs.dart';
import '../util.dart';
import '../widgets/chat_body.dart';
import '../widgets/add_members_sheet.dart';
import '../widgets/common.dart';

/// One friend group: Chat, Challenges (only members can join) and Members.
class GroupScreen extends StatefulWidget {
  final Map<String, dynamic> group;
  const GroupScreen({super.key, required this.group});
  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  int _tab = 0;
  late String _name = '${widget.group['name']}';
  late bool _isAdmin = widget.group['is_admin'] == true;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _challenges = [];
  bool _loadingCh = true;
  final Set<String> _busy = {};
  Timer? _timer;
  late final Stream<List<Map<String, dynamic>>> _stream;
  late final TypingChannel _typing = TypingChannel('typing:g:$_gid');
  bool _muted = false;

  String get _gid => widget.group['id'].toString();
  String get _chatKey => 'g:$_gid';

  @override
  void initState() {
    super.initState();
    chatNotifier.open = 'g:$_gid';
    _typing.start();
    SoundPrefs.load().then((_) {
      if (mounted) setState(() => _muted = SoundPrefs.isMuted(_chatKey));
    });
    _stream = sb.from('group_messages').stream(primaryKey: ['id']).eq('group_id', _gid).order('created_at', ascending: true);
    sb.rpc('purge_expired_chats').then((_) {}, onError: (_) {});
    _loadMembers();
    _loadChallenges();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _tab == 1) _loadChallenges(silent: true);
    });
  }

  @override
  void dispose() {
    if (chatNotifier.open == 'g:$_gid') chatNotifier.open = null;
    _typing.stopTyping();
    _typing.dispose();
    _timer?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic r) => (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _loadMembers() async {
    try {
      final r = await sb.rpc('group_member_list', params: {'p_group': _gid});
      if (!mounted) return;
      final l = _list(r);
      setState(() {
        _members = l;
        _isAdmin = l.any((m) => m['id'] == myId && m['role'] == 'admin');
      });
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _loadChallenges({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loadingCh = true);
    try {
      // declare winners of challenges that just ended (safe before update_6.sql: ignored)
      try {
        await sb.rpc('finalize_ended_challenges');
      } catch (_) {}
      final r = await sb.rpc('group_challenges_overview', params: {'p_group': _gid});
      // ended challenges are removed from the list
      if (mounted) setState(() => _challenges = _list(r).where((c) => _daysLeft(c['ends_on']) > 0).toList());
    } catch (e) {
      if (mounted && !silent) toast(context, errText(e));
    }
    if (mounted) setState(() => _loadingCh = false);
  }

  Map<String, String> get _names => {for (final m in _members) '${m['id']}': '${m['name']}'};

  // ---------- group actions ----------
  Future<void> _toggleMute() async {
    final now = await SoundPrefs.toggleMute(_chatKey);
    if (!mounted) return;
    setState(() => _muted = now);
    toast(context, now ? 'Notifications muted for this group' : 'Notifications turned on');
  }

  Future<void> _rename() async {
    final v = await askTextBox(context, 'Rename group', _name, hint: 'Group name');
    if (v == null || v.isEmpty || v == _name) return;
    try {
      await sb.rpc('rename_group', params: {'p_group': _gid, 'p_name': v});
      if (mounted) setState(() => _name = v);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _clear() async {
    if (!await confirmBox(context, 'Clear group chat?', 'All messages will be deleted for everyone.', ok: 'Clear', danger: true)) return;
    try {
      await sb.rpc('clear_group_chat', params: {'p_group': _gid});
      if (mounted) toast(context, 'Chat cleared');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _leave() async {
    if (!await confirmBox(context, 'Leave "$_name"?', 'You will no longer see this group, its chat or its challenges.', ok: 'Leave', danger: true)) {
      return;
    }
    try {
      await sb.rpc('leave_group', params: {'p_group': _gid});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _delete() async {
    if (!await confirmBox(context, 'Delete "$_name"?', 'The group, its chat and its challenges are deleted for everyone. This cannot be undone.',
        ok: 'Delete', danger: true)) {
      return;
    }
    try {
      await sb.rpc('delete_group', params: {'p_group': _gid});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _addMembers() async {
    final added = await showAddMembersSheet(context, _gid, _members.map((m) => '${m['id']}').toSet());
    if (added == true) {
      if (mounted) toast(context, 'Members added');
      await _loadMembers();
    }
  }

  // ---------- challenges ----------
  Future<void> _newChallenge() async {
    final r = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const _ChallengeDialog());
    if (r == null) return;
    try {
      await sb.rpc('create_group_challenge', params: {
        'p_group': _gid,
        'p_title': r['title'],
        'p_icon': r['icon'],
        'p_goal': r['goal'],
        'p_days': r['days'],
      });
      if (mounted) toast(context, 'Challenge created! Members can join now');
      await _loadChallenges(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _join(String id) async {
    try {
      await sb.from('challenge_members').insert({'challenge_id': id, 'user_id': myId});
      await _loadChallenges(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _log(String id) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      final r = await sb.rpc('log_challenge', params: {'p_challenge': id, 'p_verified': app.bandConnected});
      final m = Map<String, dynamic>.from(r as Map);
      if (mounted) toast(context, '${m['message']}');
      await _loadChallenges(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _report(String challengeId, Map<String, dynamic> user) async {
    final reason = await askTextBox(context, 'Report ${user['name']}?', '', hint: 'Why is this score not real?', ok: 'Report');
    if (reason == null) return;
    try {
      await sb.from('reports').insert({
        'reporter': myId,
        'challenge_id': challengeId,
        'reported_user': user['user_id'],
        'reason': reason,
      });
      if (mounted) toast(context, 'Report sent. Thank you!');
      await _loadChallenges(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  int _daysLeft(dynamic endsOn) {
    final d = DateTime.tryParse('$endsOn');
    if (d == null) return 0;
    final n = DateTime.now();
    final diff = d.difference(DateTime(n.year, n.month, n.day)).inDays;
    return diff < 0 ? 0 : diff;
  }

  Widget _challengeCard(Map<String, dynamic> c) {
    final id = c['id'].toString();
    final joined = c['joined'] == true;
    final loggedToday = c['logged_today'] == true;
    final goal = numI(c['goal']);
    final mine = numI(c['my_points']);
    final board = (c['board'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final left = _daysLeft(c['ends_on']);
    final verified = app.bandConnected;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0xFFF1F0FB), borderRadius: BorderRadius.circular(15)),
              child: Center(child: Text('${c['icon']}', style: const TextStyle(fontSize: 22))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c['title']}', style: t(14, w: FontWeight.w800)),
                Text('${left == 0 ? 'Ended' : '$left days left'} · ${c['members']} joined', style: t(11, color: C.mute)),
              ]),
            ),
            if (!joined)
              PillButton('Join', onTap: left == 0 ? null : () => _join(id))
            else if (loggedToday)
              const PillButton('Done today ✓', bg: Color(0xFFF1F0FB), fg: C.mute)
            else
              PillButton(
                _busy.contains(id) ? '...' : (verified ? 'Log +20 ✓' : 'Log +10'),
                bg: const Color(0xFFE8F7EE),
                fg: C.green,
                onTap: left == 0 ? null : () => _log(id),
              ),
          ]),
          if (joined) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: goal == 0 ? 0 : (mine / goal).clamp(0.0, 1.0).toDouble(),
                minHeight: 8,
                color: C.orange,
                backgroundColor: const Color(0xFFEBEAF5),
              ),
            ),
            const SizedBox(height: 4),
            Text('$mine / $goal points', style: t(11, color: C.mute)),
          ],
          if (board.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xFFF0EFF8)),
            const SizedBox(height: 4),
            for (var i = 0; i < board.length; i++)
              Builder(builder: (context) {
                final u = board[i];
                final me = u['user_id'] == myId;
                const medals = ['🥇', '🥈', '🥉'];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 24, child: Text(i < 3 ? medals[i] : '${i + 1}', style: t(12, w: FontWeight.w700))),
                    Text('${u['avatar']} ', style: const TextStyle(fontSize: 14)),
                    Expanded(
                      child: Text(me ? 'You' : '${u['name']}', style: t(12, w: FontWeight.w700, color: me ? C.indigo : C.ink)),
                    ),
                    Text('${u['points']}', style: t(12, w: FontWeight.w800, color: me ? C.indigo : C.ink)),
                    if (!me)
                      InkWell(
                        onTap: () => _report(id, u),
                        child: const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(Icons.flag_outlined, size: 16, color: C.mute),
                        ),
                      ),
                  ]),
                );
              }),
          ],
        ]),
      ),
    );
  }

  Widget _challengesTab() => RefreshIndicator(
        onRefresh: _loadChallenges,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
          children: [
            GestureDetector(
              onTap: _newChallenge,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(18)),
                child: Center(child: Text('＋  Create group challenge', style: t(13, w: FontWeight.w800, color: Colors.white))),
              ),
            ),
            if (_loadingCh)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (_challenges.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('No challenges yet. Create one and compete with your group!',
                      textAlign: TextAlign.center, style: t(12, color: C.mute)),
                ),
              )
            else
              ..._challenges.map(_challengeCard),
          ],
        ),
      );

  Widget _membersTab() => ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
        children: [
          if (_isAdmin)
            GestureDetector(
              onTap: _addMembers,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(18)),
                child: Center(child: Text('＋  Add friends to group', style: t(13, w: FontWeight.w800, color: Colors.white))),
              ),
            ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(children: [
              for (final m in _members)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(color: Color(0xFFF1F0FB), shape: BoxShape.circle),
                      child: Center(child: Text('${m['avatar']}', style: const TextStyle(fontSize: 20))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m['id'] == myId ? '${m['name']} (You)' : '${m['name']}', style: t(14, w: FontWeight.w800)),
                        Text('@${m['username']}', style: t(11, color: C.mute)),
                      ]),
                    ),
                    if (m['role'] == 'admin') const PillButton('Admin', bg: Color(0xFFF1F0FB), fg: C.indigo),
                  ]),
                ),
            ]),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    const tabs = ['Chat', 'Challenges', 'Members'];
    return Scaffold(
      backgroundColor: const Color(0xFFFBFAFF),
      body: Column(children: [
        ValueListenableBuilder<Set<String>>(
          valueListenable: _typing.typers,
          builder: (_, __, ___) =>
        ChatHeader(
          avatar: Text('${widget.group['icon'] ?? '👥'}', style: const TextStyle(fontSize: 20)),
          title: _name,
          subtitle: _typing.typers.value.isNotEmpty
              ? '${_typing.typers.value.map((i) => _names[i] ?? 'Someone').take(2).join(', ')} typing...'
              : '${_members.isEmpty ? widget.group['members'] : _members.length} members',
          menu: [
            menuItem('mute', _muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                _muted ? 'Unmute notifications' : 'Mute notifications'),
            menuItem('rename', Icons.edit_outlined, 'Rename group'),
            if (_isAdmin) menuItem('clear', Icons.delete_sweep_outlined, 'Clear chat'),
            menuItem('leave', Icons.logout_rounded, 'Leave group', danger: true),
            if (_isAdmin) menuItem('delete', Icons.delete_forever_outlined, 'Delete group', danger: true),
          ],
          onMenu: (v) {
            switch (v) {
              case 'mute':
                _toggleMute();
              case 'rename':
                _rename();
              case 'clear':
                _clear();
              case 'leave':
                _leave();
              case 'delete':
                _delete();
            }
          },
          bottom: Container(
            padding: const EdgeInsets.all(4),
            margin: const EdgeInsets.only(left: 4, right: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .35), borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _tab = i);
                      if (i == 1) _loadChallenges(silent: true);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _tab == i ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(child: Text(tabs[i], style: t(12, w: FontWeight.w700, color: _tab == i ? C.ink : Colors.white))),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        ),
        Expanded(
          child: _tab == 0
              ? ChatBody(
                  stream: _stream,
                  belongs: (m) => m['group_id'].toString() == _gid,
                  canDelete: (m) => m['sender'] == myId || _isAdmin,
                  showNames: true,
                  names: _names,
                  onSend: (text) => sb.from('group_messages').insert({'group_id': _gid, 'sender': myId, 'body': text}),
                  onEdit: (m, text) => sb
                      .from('group_messages')
                      .update({'body': text, 'edited_at': DateTime.now().toUtc().toIso8601String()}).eq('id', m['id']),
                  typing: _typing,
                  onDelete: (m) => sb.from('group_messages').delete().eq('id', m['id']),
                )
              : _tab == 1
                  ? _challengesTab()
                  : _membersTab(),
        ),
      ]),
    );
  }
}

/// Popup to create a group challenge (name, emoji, goal, days).
class _ChallengeDialog extends StatefulWidget {
  const _ChallengeDialog();
  @override
  State<_ChallengeDialog> createState() => _ChallengeDialogState();
}

class _ChallengeDialogState extends State<_ChallengeDialog> {
  final _title = TextEditingController();
  String _icon = '🏆';
  int _goal = 200;
  int _days = 7;
  bool _err = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool on, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: on ? C.indigo : C.field,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(label, style: t(12, w: FontWeight.w800, color: on ? Colors.white : C.ink)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const icons = ['🏆', '💧', '👟', '🏃', '🧘', '📚', '🌙', '💪'];
    return AlertDialog(
      title: Text('Group challenge', style: t(16, w: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _title,
            maxLength: 40,
            style: t(14),
            decoration: fieldDeco('Challenge name', error: _err).copyWith(counterText: ''),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final i in icons)
              GestureDetector(
                onTap: () => setState(() => _icon = i),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _icon == i ? const Color(0xFFE9E5FF) : C.field,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: _icon == i ? C.indigo : Colors.transparent, width: 1.5),
                  ),
                  child: Center(child: Text(i, style: const TextStyle(fontSize: 19))),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          Text('Goal points', style: t(12, w: FontWeight.w800, color: C.mute)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final g in [100, 200, 300, 500]) _chip('$g', _goal == g, () => setState(() => _goal = g)),
          ]),
          const SizedBox(height: 12),
          Text('Runs for', style: t(12, w: FontWeight.w800, color: C.mute)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in [3, 7, 14, 30]) _chip('$d days', _days == d, () => setState(() => _days = d)),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (_title.text.trim().isEmpty) {
              setState(() => _err = true);
              return;
            }
            Navigator.pop(context, {'title': _title.text.trim(), 'icon': _icon, 'goal': _goal, 'days': _days});
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
