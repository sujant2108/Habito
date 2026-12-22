import 'package:flutter/material.dart';

import '../chat_notifier.dart';
import '../presence.dart';
import '../sound_prefs.dart';
import '../util.dart';
import '../widgets/chat_body.dart';

/// Real-time chat with a friend. Messages disappear after 24 hours.
class ChatScreen extends StatefulWidget {
  final Map<String, dynamic> peer;
  const ChatScreen({super.key, required this.peer});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final Stream<List<Map<String, dynamic>>> _stream;
  late final TypingChannel _typing = TypingChannel(TypingChannel.dmTopic(myId, _peerId));
  bool _muted = false;

  String get _peerId => widget.peer['id'].toString();
  String get _chatKey => 'u:$_peerId';

  @override
  void dispose() {
    if (chatNotifier.open == 'u:$_peerId') chatNotifier.open = null;
    _typing.stopTyping();
    _typing.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    chatNotifier.open = 'u:$_peerId';
    _typing.start();
    SoundPrefs.load().then((_) {
      if (mounted) setState(() => _muted = SoundPrefs.isMuted(_chatKey));
    });
    _stream = sb.from('messages').stream(primaryKey: ['id']).order('created_at', ascending: true);
    sb.rpc('purge_expired_chats').then((_) {}, onError: (_) {}); // before update_5.sql: ignored
  }

  bool _belongs(Map<String, dynamic> m) {
    final me = myId;
    return (m['sender'] == me && m['receiver'] == _peerId) || (m['sender'] == _peerId && m['receiver'] == me);
  }

  Future<void> _send(String text) =>
      sb.from('messages').insert({'sender': myId, 'receiver': _peerId, 'body': text});

  Future<void> _edit(Map<String, dynamic> m, String text) =>
      sb.from('messages').update({'body': text, 'edited_at': DateTime.now().toUtc().toIso8601String()}).eq('id', m['id']);

  Future<void> _toggleMute() async {
    final now = await SoundPrefs.toggleMute(_chatKey);
    if (!mounted) return;
    setState(() => _muted = now);
    toast(context, now ? 'Notifications muted for ${widget.peer['name']}' : 'Notifications turned on');
  }

  Future<void> _clear() async {
    final ok = await confirmBox(
      context,
      'Clear this chat?',
      'All messages with ${widget.peer['name']} will be deleted for both of you.',
      ok: 'Clear',
      danger: true,
    );
    if (!ok) return;
    try {
      await sb.rpc('clear_chat', params: {'p_peer': _peerId});
      if (mounted) toast(context, 'Chat cleared');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBFAFF),
      body: Column(children: [
        // redraws when the friend goes online/offline or starts typing
        ListenableBuilder(
          listenable: Listenable.merge([presence.online, _typing.typers]),
          builder: (_, __) {
            final typing = _typing.typers.value.contains(_peerId);
            final online = presence.isOnline(_peerId);
            return ChatHeader(
              avatar: Text('${widget.peer['avatar']}', style: const TextStyle(fontSize: 20)),
              title: '${widget.peer['name']}',
              subtitle: typing ? 'typing...' : (online ? 'online' : '@${widget.peer['username']}'),
              online: online,
              menu: [
                menuItem('mute', _muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                    _muted ? 'Unmute notifications' : 'Mute notifications'),
                menuItem('clear', Icons.delete_sweep_outlined, 'Clear chat', danger: true),
              ],
              onMenu: (v) {
                if (v == 'clear') _clear();
                if (v == 'mute') _toggleMute();
              },
            );
          },
        ),
        Expanded(
          child: ChatBody(
            stream: _stream,
            belongs: _belongs,
            canDelete: (m) => m['sender'] == myId,
            onSend: _send,
            onEdit: _edit,
            typing: _typing,
            onDelete: (m) => sb.from('messages').delete().eq('id', m['id']),
          ),
        ),
      ]),
    );
  }
}
