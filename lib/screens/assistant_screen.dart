import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import '../ai_chat.dart';
import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/chat_input.dart';
import '../widgets/common.dart';
import '../widgets/mascot.dart';

class _Prop {
  final String title, subtitle, icon;
  bool added = false;
  _Prop(this.title, this.subtitle, this.icon);
}

class _Msg {
  final bool me;
  final String text;
  final List<_Prop> props;
  bool dismissed = false;
  _Msg(this.me, this.text, [this.props = const []]);
}

/// Habito Buddy: an AI friend / trainer (Gemini through a Supabase Edge Function).
/// It only PROPOSES habits. Nothing is added until the user taps Add.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  final _rnd = Random();
  bool _busy = false;
  bool _basic = false; // true when the AI function could not be reached
  String _why = ''; // the real reason, shown in the orange banner
  String _persona = 'friend';

  static const _tips = [
    'Start tiny: do a habit for just 2 minutes. Showing up matters more than size.',
    'Attach a new habit to one you already do, like water right after brushing your teeth.',
    'Never miss twice. If you skip a day, make the next day your top priority.',
    'Put your water bottle where you can see it. Cues beat willpower.',
    'Track it today. Checking a habit off feels good and builds your streak.',
  ];

  // simple offline answers, used only if the AI is not reachable
  String _basicReply(String q) {
    final s = q.toLowerCase();
    final left = app.habits
        .where((h) => !app.doneToday.contains(h['id'].toString()))
        .map((h) => '${h['icon']} ${h['title']}')
        .toList();
    if (s.contains('tip')) return _tips[_rnd.nextInt(_tips.length)];
    if (s.contains('goal')) {
      return 'Your main goal is "${app.goal}". You can change it in Settings > My profile. '
          'Today you have done ${app.done} of ${app.total} habits.';
    }
    if (s.contains('schedule') || s.contains('today') || s.contains('next') || s.contains('left')) {
      if (left.isEmpty) return 'You finished every habit today. Amazing! 🎉';
      return 'Still to do today:\n${left.take(5).join('\n')}';
    }
    if (s.contains('water')) return "You've had ${app.water} of 8 glasses today. ${app.water >= 8 ? 'Goal reached! 💧' : 'Keep sipping!'}";
    if (s.contains('sleep')) return 'You logged ${fmtNum(app.sleep)} hours of sleep. Most adults do best with 7 to 9.';
    if (s.contains('streak')) return 'Your streak is ${app.streak} day${app.streak == 1 ? '' : 's'}.';
    return 'The AI buddy is not connected right now, so I can only answer simple things: tips, goals, schedule, water, sleep or streak.';
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        }
      });

  Future<void> _ask(String text) async {
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    setState(() {
      _msgs.add(_Msg(true, q));
      _busy = true;
    });
    _toBottom();
    try {
      final r = await askBuddy(
        history: [for (final m in _msgs) ChatTurn(m.me, m.text)],
        persona: _persona,
      );
      if (!mounted) return;
      setState(() {
        _basic = false;
        _msgs.add(_Msg(false, r.text, [for (final h in r.habits) _Prop(h['title']!, h['subtitle']!, h['icon']!)]));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _why = _explain(e);
        _basic = true;
        _msgs.add(_Msg(false, _basicReply(q)));
      });
    }
    if (mounted) setState(() => _busy = false);
    _toBottom();
  }

  String _explain(Object e) {
    var status = 0;
    var server = '';
    var model = '';
    if (e is FunctionException) {
      status = e.status;
      final d = e.details;
      server = d is Map ? '${d['error'] ?? ''}' : '${d ?? ''}';
      if (d is Map) model = '${d['model'] ?? ''}';
    }
    final all = '$e $server'.toLowerCase();
    // errors that came back FROM the function (so the function exists)
    if (all.contains('gemini 404')) {
      return 'No Gemini model worked for your key (last tried \"$model\"). Check model names in ai-chat/index.ts and redeploy.';
    }
    if (all.contains('gemini 503') || all.contains('gemini 500')) return 'Google AI is busy right now. Try again in a minute.';
    if (all.contains('gemini 429')) return 'Gemini free limit reached. Try again in a while.';
    if (all.contains('gemini 400') || all.contains('gemini 403')) return 'Gemini rejected the request or key. Check GEMINI_API_KEY / model.';
    if (all.contains('gemini_api_key')) return 'GEMINI_API_KEY secret is missing in Supabase.';
    if (all.contains('timeout')) return 'Took too long. Check internet and try again.';
    if (status == 401 || status == 403 || all.contains('jwt')) return 'Not allowed ($status). Sign out and sign in again.';
    if (status == 404 && server.isEmpty) return 'Function "ai-chat" not found. Deploy it with exactly that name.';
    final msg = server.isNotEmpty ? server : '$e';
    return msg.length > 160 ? msg.substring(0, 160) : msg;
  }

  bool _has(String title) => app.habits.any((h) => '${h['title']}'.trim().toLowerCase() == title.trim().toLowerCase());

  Future<void> _addOne(_Prop p) async {
    if (p.added) return;
    await app.addHabit(p.title, p.subtitle, p.icon);
    if (!mounted) return;
    if (_has(p.title)) {
      setState(() => p.added = true);
      toast(context, 'Added "${p.title}" ✅');
    } else {
      toast(context, 'Could not add "${p.title}". Try again.');
    }
  }

  Future<void> _addAll(_Msg m) async {
    for (final p in m.props.where((p) => !p.added)) {
      await _addOne(p);
    }
  }

  Widget _proposal(_Msg m) {
    if (m.dismissed) {
      return Padding(padding: const EdgeInsets.only(top: 8), child: Text('No problem, nothing was added.', style: t(11, color: C.mute)));
    }
    final pending = m.props.where((p) => !p.added).length;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFF6F4FF), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Suggested habits', style: t(11, w: FontWeight.w800, color: C.indigo)),
        const SizedBox(height: 4),
        for (final p in m.props)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Text(p.icon, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, style: t(13, w: FontWeight.w800)),
                  if (p.subtitle.isNotEmpty) Text(p.subtitle, style: t(11, color: C.mute)),
                ]),
              ),
              GestureDetector(
                onTap: p.added ? null : () => _addOne(p),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(color: p.added ? const Color(0xFFE8F7EE) : Colors.black, shape: BoxShape.circle),
                  child: Icon(p.added ? Icons.check_rounded : Icons.add_rounded, size: 18, color: p.added ? C.green : Colors.white),
                ),
              ),
            ]),
          ),
        if (pending > 0) ...[
          const SizedBox(height: 6),
          Row(children: [
            PillButton(pending == m.props.length ? 'Add all ($pending)' : 'Add rest ($pending)', onTap: () => _addAll(m)),
            const SizedBox(width: 6),
            TextButton(
              onPressed: () => setState(() => m.dismissed = true),
              child: Text('No thanks', style: t(12, w: FontWeight.w700, color: C.mute)),
            ),
          ]),
        ],
      ]),
    );
  }

  Widget _bubble(_Msg m) => Align(
        alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .82),
          decoration: BoxDecoration(
            color: m.me ? C.indigo : Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: m.me ? null : softShadow,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(m.text, style: t(13, color: m.me ? Colors.white : C.ink)),
            if (!m.me && m.props.isNotEmpty) _proposal(m),
          ]),
        ),
      );

  Widget _typing() => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: softShadow),
          child: Text(_persona == 'trainer' ? 'Coach is thinking...' : 'Buddy is typing...', style: t(12, color: C.mute)),
        ),
      );

  Widget _personaPill(String key, String label) => GestureDetector(
        onTap: () => setState(() => _persona = key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _persona == key ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: _persona == key ? softShadow : null,
          ),
          child: Text(label, style: t(12, w: FontWeight.w800, color: _persona == key ? C.ink : C.mute)),
        ),
      );

  Widget _chip(String emoji, String label, String q) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: AppCard(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          onTap: () => _ask(q),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(label, style: t(12, w: FontWeight.w700)),
          ]),
        ),
      );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trainer = _persona == 'trainer';
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xFFE2DEFA), Color(0xFFFBFAFF), Color(0xFFFFE8D8)],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(3),
                margin: const EdgeInsets.only(right: 14),
                decoration: BoxDecoration(color: const Color(0xFFE6E4F6), borderRadius: BorderRadius.circular(17)),
                child: Row(children: [_personaPill('friend', '😊 Friend'), _personaPill('trainer', '💪 Trainer')]),
              ),
            ]),
            if (_basic)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xFFFFF1E0), borderRadius: BorderRadius.circular(12)),
                child: Text('AI is not connected (basic mode). $_why', style: t(11, color: C.orange)),
              ),
            Expanded(
              child: _msgs.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Bear(size: 130),
                        const SizedBox(height: 16),
                        Text(trainer ? 'Ready to train,\n${app.name}?' : 'Hello ${app.name},\nhow can I help?',
                            textAlign: TextAlign.center, style: t(26, w: FontWeight.w800).copyWith(height: 1.2)),
                        const SizedBox(height: 10),
                        Text(trainer ? 'Your coach for habits, sleep\nand movement' : 'Your little buddy for better\nand a happier you',
                            textAlign: TextAlign.center, style: t(13, color: C.mute)),
                      ]),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      itemCount: _msgs.length + (_busy ? 1 : 0),
                      itemBuilder: (_, i) => i == _msgs.length ? _typing() : _bubble(_msgs[i]),
                    ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                _chip('✨', 'Suggest habits', 'Suggest 3 habits for me today'),
                _chip('💡', 'Habit Tips', 'Give me habit tips'),
                _chip('🎯', 'Set-up goals', 'Help me with my goals'),
                _chip('📅', 'Schedule', "What's my schedule today?"),
              ]),
            ),
            const SizedBox(height: 8),
            ChatInput(onSend: _ask, hint: 'Ask anything ...'),
          ]),
        ),
      ),
    );
  }
}
