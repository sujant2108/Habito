import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../config.dart';
import '../util.dart';
import '../widgets/common.dart';
import '../widgets/mascot.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _signup = false;
  bool _hide = true;
  bool _busy = false;
  String _msg = '';
  bool _msgOk = false;
  String _errField = '';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  void _mode(bool s) => setState(() {
        _signup = s;
        _msg = '';
        _errField = '';
      });

  void _say(String m, {bool ok = false, String field = ''}) => setState(() {
        _msg = m;
        _msgOk = ok;
        _errField = field;
      });

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final email = _email.text.trim().toLowerCase();
    final pw = _pw.text;
    if (_signup && name.isEmpty) return _say('Enter your name', field: 'name');
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      return _say('Enter a valid email address', field: 'email');
    }
    if (pw.length < 6) return _say('Password must be at least 6 characters', field: 'pw');
    if (_signup && pw != _pw2.text) return _say('Passwords do not match', field: 'pw2');

    setState(() => _busy = true);
    try {
      if (_signup) {
        final r = await sb.auth.signUp(email: email, password: pw, data: {'name': name});
        if (r.session == null && mounted) {
          _mode(false);
          _say('Account created! Check your email to confirm, then log in.', ok: true);
        }
      } else {
        await sb.auth.signInWithPassword(email: email, password: pw);
      }
    } on AuthException catch (e) {
      _say(e.message);
    } catch (e) {
      _say(errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await sb.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : kOAuthRedirect,
      );
    } catch (e) {
      _say(errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (email.isEmpty) return _say('Enter your email first, then tap Forgot password', field: 'email');
    try {
      await sb.auth.resetPasswordForEmail(email);
      _say('Reset link sent to $email', ok: true);
    } catch (e) {
      _say(errText(e));
    }
  }

  Widget _field(String label, String emoji, TextEditingController c, String hint,
      {bool pw = false, String key = '', TextInputType? type}) {
    final err = _errField == key && key.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 5),
          child: Text(label, style: t(12, w: FontWeight.w700)),
        ),
        TextField(
          controller: c,
          obscureText: pw && _hide,
          keyboardType: type,
          autocorrect: false,
          style: t(14),
          decoration: fieldDeco(
            hint,
            error: err,
            suffix: key == 'pw'
                ? TextButton(
                    onPressed: () => setState(() => _hide = !_hide),
                    child: Text(_hide ? 'Show' : 'Hide', style: t(12, w: FontWeight.w700, color: C.indigo)))
                : null,
          ).copyWith(prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 8),
              child: Text(emoji, style: const TextStyle(fontSize: 16)))),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(children: [
              // ---------- hero ----------
              Container(
                height: 250,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [C.purpleTop, C.purpleMid]),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Stack(children: [
                    Positioned(
                      right: 20,
                      top: 34,
                      child: Column(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(14)),
                          child: Text(_signup ? 'Nice to meet you!' : 'Welcome back!',
                              style: t(11, w: FontWeight.w700, color: const Color(0xFF6A5FC4))),
                        ),
                        const SizedBox(height: 4),
                        const Frog(width: 96),
                      ]),
                    ),
                    Positioned(
                      left: 26,
                      top: 56,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_signup ? "Hello, new buddy!\nLet's start small" : 'Hey there,\ngood to see you',
                            style: t(25, w: FontWeight.w800, color: Colors.white).copyWith(height: 1.2)),
                        const SizedBox(height: 6),
                        Text(
                            _signup
                                ? 'Create an account to build better habits'
                                : 'Log in to keep your streak going',
                            style: t(13, color: Colors.white.withValues(alpha: .92))),
                      ]),
                    ),
                  ]),
                ),
              ),
              // ---------- panel ----------
              Transform.translate(
                offset: const Offset(0, -34),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(30)),
                    boxShadow: [BoxShadow(color: Color(0x2A645AB4), blurRadius: 24, offset: Offset(0, 6))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(color: C.lav, borderRadius: BorderRadius.circular(22)),
                      child: Row(children: [
                        for (final s in [false, true])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _mode(s),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _signup == s ? Colors.white : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: _signup == s ? softShadow : null,
                                ),
                                child: Center(
                                  child: Text(s ? 'Sign up' : 'Log in',
                                      style: t(14,
                                          w: FontWeight.w700,
                                          color: _signup == s ? C.ink : const Color(0xFF777777))),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    if (_signup) _field('Name', '🧸', _name, 'Your name', key: 'name'),
                    _field('Email', '✉️', _email, 'you@example.com', key: 'email', type: TextInputType.emailAddress),
                    _field('Password', '🔒', _pw, 'At least 6 characters', pw: true, key: 'pw'),
                    if (_signup) _field('Confirm password', '🔒', _pw2, 'Repeat password', pw: true, key: 'pw2'),
                    if (!_signup)
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: _forgot,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4, bottom: 6),
                            child: Text('Forgot password?', style: t(12, w: FontWeight.w700, color: C.indigo)),
                          ),
                        ),
                      ),
                    SizedBox(
                      height: 22,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(_msg, style: t(12, w: FontWeight.w700, color: _msgOk ? C.green : C.pink)),
                      ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                          elevation: 6,
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Text(_signup ? 'Create account' : 'Log in', style: t(15, w: FontWeight.w800, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Expanded(child: Divider(color: Color(0xFFECEBF5))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text('or continue with', style: t(12, color: C.mute)),
                      ),
                      const Expanded(child: Divider(color: Color(0xFFECEBF5))),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: AppCard(
                          radius: 16,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          onTap: _busy ? null : _google,
                          child: Center(child: Text('Google', style: t(13, w: FontWeight.w700))),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Center(
                      child: GestureDetector(
                        onTap: () => _mode(!_signup),
                        child: Text.rich(TextSpan(children: [
                          TextSpan(
                              text: _signup ? 'Already have an account? ' : 'New here? ',
                              style: t(13, color: const Color(0xFF777777))),
                          TextSpan(
                              text: _signup ? 'Log in' : 'Create an account',
                              style: t(13, w: FontWeight.w800, color: C.indigo)),
                        ])),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
