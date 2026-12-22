import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../theme.dart';
import '../util.dart';

/// Floating "overlay" message box: rounded white card with a soft shadow,
/// multi-line text, a mic button (speech to text) and a send button.
class ChatInput extends StatefulWidget {
  final Future<void> Function(String text) onSend;
  final String hint;

  /// Called while the user types (throttled by the caller) and with `false` when the box is emptied/sent.
  final ValueChanged<bool>? onTyping;

  /// When set, the box is in "edit message" mode with this text pre-filled.
  final Map<String, dynamic>? editing;
  final VoidCallback? onCancelEdit;
  const ChatInput({
    super.key,
    required this.onSend,
    this.hint = 'Message...',
    this.onTyping,
    this.editing,
    this.onCancelEdit,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  static const _langs = [('en_IN', 'EN'), ('hi_IN', 'हिं'), ('mr_IN', 'मरा')];

  final _ctl = TextEditingController();
  final _focus = FocusNode();
  final _speech = stt.SpeechToText();
  bool _ready = false;
  bool _listening = false;
  bool _hasText = false;
  int _lang = 0;
  String _base = '';

  @override
  void initState() {
    super.initState();
    _ctl.addListener(() {
      final h = _ctl.text.trim().isNotEmpty;
      if (h != _hasText) setState(() => _hasText = h);
      widget.onTyping?.call(h);
    });
  }

  @override
  void didUpdateWidget(covariant ChatInput old) {
    super.didUpdateWidget(old);
    final e = widget.editing;
    if (e != null && !identical(e, old.editing)) {
      // entering edit mode: put the old text in the box
      final text = '${e['body']}';
      _ctl.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      _focus.requestFocus();
    } else if (e == null && old.editing != null) {
      _ctl.clear(); // edit finished or cancelled
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _mic() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!_ready) {
      _ready = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) setState(() => _listening = false);
        },
        onError: (e) {
          if (!mounted) return;
          setState(() => _listening = false);
          toast(context, 'Mic error: ${e.errorMsg}');
        },
      );
    }
    if (!_ready) {
      if (mounted) toast(context, 'Mic is not available. Allow the Microphone permission for Habito.');
      return;
    }
    FocusScope.of(context).unfocus();
    _base = _ctl.text.trim();
    setState(() => _listening = true);
    await _speech.listen(
      localeId: _langs[_lang].$1,
      pauseFor: const Duration(seconds: 4),
      listenFor: const Duration(seconds: 60),
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
      ),
      onResult: (r) {
        final words = r.recognizedWords;
        final text = _base.isEmpty ? words : '$_base $words';
        _ctl.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      },
    );
  }

  Future<void> _send() async {
    final text = _ctl.text.trim();
    if (text.isEmpty) return;
    if (_listening) {
      await _speech.stop();
      _listening = false;
    }
    if (widget.editing == null) _ctl.clear(); // in edit mode the parent clears it once the edit is saved
    widget.onTyping?.call(false);
    await widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _listening ? C.pink : const Color(0xFFE9E7F7), width: 1.4),
            boxShadow: softShadow,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.editing != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 0),
                child: Row(children: [
                  const Icon(Icons.edit_rounded, size: 16, color: C.indigo),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Editing message', style: t(12, w: FontWeight.w700, color: C.indigo))),
                  GestureDetector(
                    onTap: widget.onCancelEdit,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded, size: 18, color: C.mute),
                    ),
                  ),
                ]),
              ),
            if (_listening)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 0),
                child: Row(children: [
                  const Icon(Icons.graphic_eq_rounded, size: 18, color: C.pink),
                  const SizedBox(width: 6),
                  Expanded(child: Text('Listening... speak now', style: t(12, w: FontWeight.w700, color: C.pink))),
                  GestureDetector(
                    onTap: () {
                      _speech.cancel();
                      setState(() {
                        _listening = false;
                        _lang = (_lang + 1) % _langs.length;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: C.lav, borderRadius: BorderRadius.circular(12)),
                      child: Text('${_langs[_lang].$2}  ⇄', style: t(11, w: FontWeight.w800, color: C.indigo)),
                    ),
                  ),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                GestureDetector(
                  onTap: _mic,
                  onLongPress: () => setState(() => _lang = (_lang + 1) % _langs.length),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: _listening ? C.pink : C.lav, shape: BoxShape.circle),
                    child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 22, color: _listening ? Colors.white : C.indigo),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: TextField(
                      controller: _ctl,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                      style: t(14),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        hintStyle: t(14, color: const Color(0xFFB4B4C6)),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _hasText ? _send : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _hasText ? Colors.black : const Color(0xFFD9D8E6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
