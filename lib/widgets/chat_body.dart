import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../presence.dart';
import '../theme.dart';
import '../util.dart';
import 'chat_input.dart';

/// How long after sending a message can still be edited.
const kEditWindow = Duration(minutes: 15);

/// Yes/No popup in the app's style. Returns true when confirmed.
Future<bool> confirmBox(BuildContext c, String title, String body, {String ok = 'Yes', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: t(16, w: FontWeight.w800)),
      content: Text(body, style: t(13)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok, style: t(13, w: FontWeight.w800, color: danger ? C.pink : C.indigo)),
        ),
      ],
    ),
  );
  return r == true;
}

/// One-line text prompt in the app's style. Returns null when cancelled.
Future<String?> askTextBox(BuildContext c, String title, String initial, {String hint = '', String ok = 'Save'}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: t(16, w: FontWeight.w800)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        maxLength: 40,
        style: t(14),
        decoration: InputDecoration(hintText: hint, counterText: ''),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: Text(ok)),
      ],
    ),
  );
}

/// Purple top bar shared by the friend chat and the group chat.
class ChatHeader extends StatelessWidget {
  final Widget avatar;
  final String title;
  final String subtitle;
  final List<PopupMenuEntry<String>> menu;
  final ValueChanged<String>? onMenu;
  final Widget? bottom;
  final bool online; // green dot on the picture
  const ChatHeader({
    super.key,
    required this.avatar,
    required this.title,
    required this.subtitle,
    this.menu = const [],
    this.onMenu,
    this.bottom,
    this.online = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.purpleTop, Color(0xFFA99BEF)]),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 12),
            child: Column(children: [
              Row(children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                ),
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Center(child: avatar),
                  ),
                  if (online) const Positioned(right: -1, bottom: -1, child: OnlineDot(size: 12)),
                ]),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: t(16, w: FontWeight.w800, color: Colors.white)),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11, color: Colors.white.withValues(alpha: .85))),
                  ]),
                ),
                if (menu.isNotEmpty)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                    color: Colors.white,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onSelected: onMenu,
                    itemBuilder: (_) => menu,
                  ),
              ]),
              if (bottom != null) ...[const SizedBox(height: 8), bottom!],
            ]),
          ),
        ),
      );
}

PopupMenuItem<String> menuItem(String value, IconData icon, String label, {bool danger = false}) => PopupMenuItem(
      value: value,
      child: Row(children: [
        Icon(icon, size: 18, color: danger ? C.pink : C.ink),
        const SizedBox(width: 10),
        Text(label, style: t(13, w: FontWeight.w700, color: danger ? C.pink : C.ink)),
      ]),
    );

/// Small green "online" dot (white ring so it stands out on any picture).
class OnlineDot extends StatelessWidget {
  final double size;
  const OnlineDot({super.key, this.size = 12});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: C.green,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      );
}

/// Three bouncing dots, shown in a message bubble while the other person types.
class TypingBubble extends StatefulWidget {
  final String? who; // group chats: "Riya"
  const TypingBubble({super.key, this.who});
  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: softShadow,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (widget.who != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(widget.who!, style: t(11, w: FontWeight.w800, color: C.orange)),
            ),
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 7,
                  height: 7,
                  margin: EdgeInsets.only(right: i == 2 ? 0 : 4, bottom: _bounce(i)),
                  decoration: const BoxDecoration(color: C.mute, shape: BoxShape.circle),
                ),
            ]),
          ),
        ]),
      );

  double _bounce(int i) {
    final p = (_c.value - i * 0.18) % 1.0;
    return p < 0.4 ? 5 * (1 - (p - 0.2).abs() / 0.2).clamp(0.0, 1.0) : 0;
  }
}

/// Message list + floating input. Used by both chats.
/// Messages disappear 24 hours after they were sent (expires_at).
class ChatBody extends StatefulWidget {
  final Stream<List<Map<String, dynamic>>> stream;
  final bool Function(Map<String, dynamic> m) belongs;
  final bool Function(Map<String, dynamic> m) canDelete;
  final Map<String, String> names; // sender id -> name, only used when showNames
  final bool showNames;
  final Future<void> Function(String text) onSend;
  final Future<void> Function(Map<String, dynamic> m) onDelete;

  /// Edit your own message (only offered for [kEditWindow] after sending). Null = no edit option.
  final Future<void> Function(Map<String, dynamic> m, String text)? onEdit;

  /// Typing indicator for this chat (null = none).
  final TypingChannel? typing;
  const ChatBody({
    super.key,
    required this.stream,
    required this.belongs,
    required this.canDelete,
    required this.onSend,
    required this.onDelete,
    this.onEdit,
    this.typing,
    this.names = const {},
    this.showNames = false,
  });

  @override
  State<ChatBody> createState() => _ChatBodyState();
}

class _ChatBodyState extends State<ChatBody> {
  final _scroll = ScrollController();
  Timer? _tick;
  int _lastCount = 0;
  Map<String, dynamic>? _editing; // the message being edited, if any

  @override
  void initState() {
    super.initState();
    // re-check every 30 s so expired messages vanish while the chat is open
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

  String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  String _left(DateTime? exp) {
    if (exp == null) return '';
    final d = exp.difference(DateTime.now());
    if (d.inMinutes <= 0) return '';
    return d.inHours >= 1 ? '${d.inHours}h left' : '${d.inMinutes}m left';
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label, {bool danger = false}) => PopupMenuItem<String>(
        value: value,
        height: 44,
        child: Row(children: [
          Icon(icon, size: 19, color: danger ? C.pink : C.indigo),
          const SizedBox(width: 10),
          Text(label, style: t(13, w: FontWeight.w800, color: danger ? C.pink : C.ink)),
        ]),
      );

  /// Small built-in popup menu that opens right where the message was long-pressed.
  Future<void> _options(Map<String, dynamic> m, Offset pos) async {
    final size = MediaQuery.of(context).size;
    final act = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, size.width - pos.dx, size.height - pos.dy),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x40645AB4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      items: [
        _item('copy', Icons.copy_rounded, 'Copy'),
        if (_canEdit(m)) _item('edit', Icons.edit_outlined, 'Edit'),
        if (widget.canDelete(m)) _item('delete', Icons.delete_outline_rounded, 'Delete', danger: true),
      ],
    );
    if (act == 'copy') {
      await Clipboard.setData(ClipboardData(text: '${m['body']}'));
      if (mounted) toast(context, 'Copied');
    } else if (act == 'edit') {
      setState(() => _editing = m);
    } else if (act == 'delete') {
      if (identical(_editing, m) || _editing?['id'] == m['id']) setState(() => _editing = null);
      try {
        await widget.onDelete(m);
      } catch (e) {
        if (mounted) toast(context, errText(e));
      }
    }
  }

  /// Only my own messages, and only for a short time after they were sent.
  bool _canEdit(Map<String, dynamic> m) {
    if (widget.onEdit == null || m['sender'] != myId) return false;
    final sent = _dt(m['created_at']);
    return sent != null && DateTime.now().difference(sent) < kEditWindow;
  }

  Future<void> _send(String text) async {
    final ed = _editing;
    try {
      if (ed != null) {
        if (text != '${ed['body']}') {
          if (!_canEdit(ed)) {
            if (mounted) toast(context, 'Too late to edit - messages can be edited for ${kEditWindow.inMinutes} minutes');
          } else {
            await widget.onEdit!(ed, text);
          }
        }
        if (mounted) setState(() => _editing = null);
      } else {
        await widget.onSend(text);
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: widget.stream,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text(errText(snap.error!), style: t(12, color: C.pink)));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final now = DateTime.now();
            final msgs = snap.data!.where((m) {
              if (!widget.belongs(m)) return false;
              final e = _dt(m['expires_at']);
              return e == null || e.isAfter(now);
            }).toList();
            if (msgs.length != _lastCount) {
              _lastCount = msgs.length;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
              });
            }
            return ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              itemCount: msgs.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: C.lav, borderRadius: BorderRadius.circular(14)),
                        child: Text(
                          msgs.isEmpty ? '🕒 Say hi 👋  Messages disappear after 24 hours' : '🕒 Messages disappear after 24 hours',
                          style: t(11, color: C.mute),
                        ),
                      ),
                    ),
                  );
                }
                final m = msgs[i - 1];
                final mine = m['sender'] == myId;
                final sent = _dt(m['created_at']);
                final left = _left(_dt(m['expires_at']));
                final who = widget.names['${m['sender']}'] ?? 'Member';
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onLongPressStart: (d) => _options(m, d.globalPosition),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .75),
                      decoration: BoxDecoration(
                        color: mine ? C.indigo : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(mine ? 18 : 4),
                          bottomRight: Radius.circular(mine ? 4 : 18),
                        ),
                        boxShadow: mine ? null : softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.showNames && !mine)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(who, style: t(11, w: FontWeight.w800, color: C.orange)),
                            ),
                          Text('${m['body']}', style: t(13, color: mine ? Colors.white : C.ink)),
                          const SizedBox(height: 3),
                          Text(
                            '${sent == null ? '' : _clock(sent)}${m['edited_at'] == null ? '' : '  ·  edited'}${left.isEmpty ? '' : '  ·  $left'}',
                            style: t(9, color: mine ? Colors.white.withValues(alpha: .7) : C.mute),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      if (widget.typing != null)
        ValueListenableBuilder<Set<String>>(
          valueListenable: widget.typing!.typers,
          builder: (_, ids, __) {
            if (ids.isEmpty) return const SizedBox.shrink();
            final who = widget.showNames
                ? ids.map((i) => widget.names[i] ?? 'Someone').take(2).join(', ')
                : null;
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
              child: Align(alignment: Alignment.centerLeft, child: TypingBubble(who: who)),
            );
          },
        ),
      ChatInput(
        onSend: _send,
        editing: _editing,
        onCancelEdit: () => setState(() => _editing = null),
        onTyping: widget.typing == null ? null : (on) => on ? widget.typing!.ping() : widget.typing!.stopTyping(),
      ),
    ]);
  }
}
