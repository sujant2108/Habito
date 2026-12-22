import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../presence.dart';
import '../sound_prefs.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/chat_body.dart';
import '../widgets/new_group_sheet.dart';
import 'chat_screen.dart';
import 'group_screen.dart';

class HabitsScreen extends StatefulWidget {
  final bool active;
  const HabitsScreen({super.key, required this.active});
  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  int _tab = 0;
  List<Map<String, dynamic>> _challenges = [];
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _groups = [];
  bool _aiTried = false; // ask for today's AI challenges once per app session
  bool _loading = true;
  String? _error;
  Timer? _timer;
  final _friendCtl = TextEditingController();
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    SoundPrefs.load().then((_) {
      if (mounted) setState(() {});
    });
    _refresh();
    // light polling so leaderboards stay fresh
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (widget.active && mounted) _refresh(silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant HabitsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _refresh(silent: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _friendCtl.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      try {
        await sb.rpc('ensure_daily_challenges');
      } catch (_) {}
      // declare winners of challenges that just ended (safe before update_6.sql: ignored)
      try {
        await sb.rpc('finalize_ended_challenges');
      } catch (_) {}
      final c = await sb.rpc('challenges_overview');
      final f = await sb.rpc('my_friends');
      // Phase 5: groups + hide group-only challenges (safe before update_5.sql is run)
      var hide = <String>{};
      var groups = <Map<String, dynamic>>[];
      try {
        final h = await sb.rpc('group_challenge_ids');
        hide = (h as List).map((e) => e.toString()).toSet();
        final g = await sb.rpc('my_groups');
        groups = (g as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {}
      if (!silent) {
        try {
          await sb.rpc('purge_expired_chats');
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _challenges = (c as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((e) => !hide.contains(e['id'].toString()))
            .where((e) => _daysLeft(e['ends_on']) > 0) // ended challenges are removed
            .toList();
        _friends = (f as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _error = null;
      });
      if (!_aiTried) {
        _aiTried = true;
        _dailyAiChallenges();
      }
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Asks the server for today's AI challenges. Only the first user of the day actually creates them.
  void _dailyAiChallenges() {
    sb.functions.invoke('daily-challenges').timeout(const Duration(seconds: 60)).then((r) {
      final d = r.data;
      final n = d is Map && d['created'] is int ? d['created'] as int : 0;
      if (n > 0 && mounted) {
        toast(context, '$n new AI challenges added today ✨');
        _refresh(silent: true);
      }
    }, onError: (_) {});
  }

  Future<void> _join(String id) async {
    try {
      await sb.from('challenge_members').insert({'challenge_id': id, 'user_id': myId});
      await _refresh(silent: true);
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
      await _refresh(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _report(String challengeId, Map<String, dynamic> user) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Report ${user['name']}?', style: t(16, w: FontWeight.w800)),
        content: TextField(
          controller: reason,
          decoration: const InputDecoration(hintText: 'Why do you think this score is not real?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Report')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await sb.from('reports').insert({
        'reporter': myId,
        'challenge_id': challengeId,
        'reported_user': user['user_id'],
        'reason': reason.text.trim(),
      });
      if (mounted) toast(context, 'Report sent. Thank you!');
      await _refresh(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _addFriend() async {
    final ctl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add friend', style: t(16, w: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: ctl,
            autofocus: true,
            autocorrect: false,
            style: t(14),
            decoration: fieldDeco('Friend username'),
            onSubmitted: (x) => Navigator.pop(ctx, x.trim()),
          ),
          const SizedBox(height: 8),
          Text('Your username: @${app.username}', style: t(11, color: C.mute)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    ctl.dispose();
    if (v == null || v.isEmpty) return;
    try {
      await sb.rpc('add_friend', params: {'p_username': v});
      if (mounted) toast(context, 'Friend added!');
      await _refresh(silent: true);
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
    final discarded = c['discarded'] == true;
    final loggedToday = c['logged_today'] == true;
    final goal = numI(c['goal']);
    final mine = numI(c['my_points']);
    final board = (c['board'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final left = _daysLeft(c['ends_on']);
    final verified = app.bandConnected;
    const medals = ['🥇', '🥈', '🥉', '4', '5'];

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
                Text('${left == 0 ? 'Ended' : '$left days left'} · ${c['members']} people', style: t(11, color: C.mute)),
              ]),
            ),
            if (discarded)
              const PillButton('Removed', bg: Color(0xFFFFEEF0), fg: C.pink)
            else if (!joined)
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
          if (joined && !discarded) ...[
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
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 24, child: Text(medals[i], style: t(12, w: FontWeight.w700))),
                    Text('${u['avatar']} ', style: const TextStyle(fontSize: 14)),
                    Expanded(
                      child: Text(me ? 'You' : '${u['name']}',
                          style: t(12, w: FontWeight.w700, color: me ? C.indigo : C.ink)),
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

  Future<void> _removeFriend(Map<String, dynamic> f) async {
    final ok = await confirmBox(
      context,
      'Remove ${f['name']}?',
      'They will be removed from your friends and your chat with them will be cleared. You can add them again later with their username.',
      ok: 'Remove',
      danger: true,
    );
    if (!ok) return;
    final me = myId;
    final fid = f['id'].toString();
    try {
      await sb
          .from('friendships')
          .delete()
          .or('and(requester.eq.$me,addressee.eq.$fid),and(requester.eq.$fid,addressee.eq.$me)');
      try {
        await sb.rpc('clear_chat', params: {'p_peer': fid});
      } catch (_) {}
      if (mounted) toast(context, '${f['name']} removed');
      await _refresh(silent: true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _newGroup() async {
    final made = await showNewGroupSheet(context, _friends);
    if (made == true) {
      if (mounted) toast(context, 'Group created!');
      await _refresh(silent: true);
    }
  }

  Widget _groupsSection() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
          child: Row(children: [
            Expanded(child: Text('Groups', style: t(14, w: FontWeight.w800))),
            GestureDetector(
              onTap: _addFriend,
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: softShadow),
                child: const Icon(Icons.person_add_alt_1_rounded, size: 19, color: C.indigo),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _newGroup,
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: softShadow),
                child: const Icon(Icons.groups_rounded, size: 21, color: C.indigo),
              ),
            ),
          ]),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            if (_groups.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text('No groups yet. Pick a few friends and start one.', style: t(12, color: C.mute)),
              ),
            for (final g in _groups)
              InkWell(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => GroupScreen(group: g)));
                  if (mounted) _refresh(silent: true);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(color: Color(0xFFE9E5FF), shape: BoxShape.circle),
                      child: Center(child: Text('${g['icon']}', style: const TextStyle(fontSize: 21))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${g['name']}', style: t(14, w: FontWeight.w800)),
                        Text('${g['members']} members · tap to open', style: t(11, color: C.mute)),
                      ]),
                    ),
                    if (SoundPrefs.isMuted('g:${g['id']}'))
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.notifications_off_outlined, size: 16, color: C.mute),
                      ),
                    const Icon(Icons.groups_rounded, size: 22),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
          child: Text('Friends', style: t(14, w: FontWeight.w800)),
        ),
      ]);

  Widget _friendsTab() => ValueListenableBuilder<Set<String>>(
      valueListenable: presence.online,
      builder: (_, online, __) => Column(children: [
        _groupsSection(),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            if (_friends.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text('No friends yet. Add one using their username.', style: t(12, color: C.mute)),
              ),
            for (final f in _friends)
              Dismissible(
                key: ValueKey('friend-${f['id']}'),
                direction: DismissDirection.endToStart,
                confirmDismiss: (_) async {
                  await _removeFriend(f); // asks first, then removes; list refreshes itself
                  return false;
                },
                background: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.only(right: 20),
                  alignment: Alignment.centerRight,
                  decoration: BoxDecoration(color: C.pink, borderRadius: BorderRadius.circular(18)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.person_remove_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 6),
                    Text('Remove', style: t(13, w: FontWeight.w800, color: Colors.white)),
                  ]),
                ),
                child: Material(
                  color: Colors.white,
                  child: InkWell(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(peer: f)));
                  if (mounted) setState(() {}); // mute icon may have changed
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(color: Color(0xFFF1F0FB), shape: BoxShape.circle),
                        child: Center(child: Text('${f['avatar']}', style: const TextStyle(fontSize: 21))),
                      ),
                      if (online.contains('${f['id']}')) const Positioned(right: 0, bottom: 0, child: OnlineDot(size: 13)),
                    ]),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${f['name']}', style: t(14, w: FontWeight.w800)),
                        Text('@${f['username']} · tap to chat, swipe to remove', style: t(11, color: C.mute)),
                      ]),
                    ),
                    if (SoundPrefs.isMuted('u:${f['id']}'))
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.notifications_off_outlined, size: 16, color: C.mute),
                      ),
                    const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  ]),
                ),
                ),
                ),
              ),
          ]),
        ),
      ]));

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8678E4), Color(0xFFA99BEF), Color(0xFFF7F5FD)],
          stops: [0.0, 0.25, 0.5],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 120),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
                child: Text('Habits', style: t(18, w: FontWeight.w800, color: Colors.white)),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .35), borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  for (var i = 0; i < 2; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _tab == i ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(
                            child: Text(i == 0 ? 'Challenges' : 'Friends',
                                style: t(13, w: FontWeight.w700, color: _tab == i ? C.ink : Colors.white)),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    color: const Color(0xFFFFEEF0),
                    padding: const EdgeInsets.all(10),
                    child: Text(_error!, style: t(12, color: C.pink)),
                  ),
                ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
              else if (_tab == 0)
                ..._challenges.map(_challengeCard)
              else
                _friendsTab(),
            ],
          ),
        ),
      ),
    );
  }
}
