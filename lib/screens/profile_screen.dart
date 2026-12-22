import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _avatars = ['🧸', '🦊', '🐼', '🐸', '🐯', '🐨', '🦁', '🐙'];
  static const _goals = ['Drink more water', 'Exercise regularly', 'Sleep better', 'Build a daily routine'];

  final _name = TextEditingController(text: app.name);
  final _user = TextEditingController(text: app.username);
  final _phone = TextEditingController();
  final _age = TextEditingController();
  late String _avatar = _avatars.contains(app.avatar) ? app.avatar : _avatars.first;
  late String _goal = _goals.contains(app.goal) ? app.goal : _goals.first;
  String _msg = '';
  bool _ok = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPrivate();
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _phone.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _loadPrivate() async {
    try {
      final p = await sb.from('profile_private').select().eq('id', myId).maybeSingle();
      if (p != null && mounted) {
        setState(() {
          _phone.text = (p['phone'] ?? '').toString();
          _age.text = p['age'] == null ? '' : p['age'].toString();
        });
      }
    } catch (_) {}
  }

  void _say(String m, {bool ok = false}) => setState(() {
        _msg = m;
        _ok = ok;
      });

  Future<void> _save() async {
    final n = _name.text.trim();
    final u = _user.text.trim().toLowerCase();
    if (n.isEmpty) return _say('Enter your name');
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
      return _say('Username: 3-20 letters, numbers or _');
    }
    final ageTxt = _age.text.trim();
    final age = ageTxt.isEmpty ? null : int.tryParse(ageTxt);
    if (ageTxt.isNotEmpty && (age == null || age < 5 || age > 110)) return _say('Enter a valid age');

    setState(() => _busy = true);
    try {
      await sb.from('profiles').update({'name': n, 'username': u, 'avatar': _avatar, 'goal': _goal}).eq('id', myId);
      await sb.from('profile_private').upsert({
        'id': myId,
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'age': age,
      });
      await app.load();
      _say('Profile saved', ok: true);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) Navigator.pop(context);
    } on PostgrestException catch (e) {
      _say(e.code == '23505' ? 'That username is already taken' : e.message);
    } catch (e) {
      _say(errText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 12, bottom: 5),
        child: Text(s, style: t(12, w: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final email = sb.auth.currentUser?.email ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFFBFAFF),
      body: Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.purpleTop, Color(0xFFA99BEF)]),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 16, 14),
              child: Row(children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                ),
                Text('My profile', style: t(18, w: FontWeight.w800, color: Colors.white)),
              ]),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in _avatars)
                    GestureDetector(
                      onTap: () => setState(() => _avatar = a),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _avatar == a ? Colors.white : const Color(0xFFF1F0FB),
                          border: Border.all(color: _avatar == a ? C.indigo : Colors.transparent, width: 2),
                        ),
                        child: Center(child: Text(a, style: const TextStyle(fontSize: 23))),
                      ),
                    ),
                ],
              ),
              _label('Name'),
              TextField(controller: _name, maxLength: 24, style: t(14), decoration: fieldDeco('Your name').copyWith(counterText: '')),
              _label('Username (friends find you with this)'),
              TextField(controller: _user, autocorrect: false, style: t(14), decoration: fieldDeco('username')),
              _label('Email'),
              TextField(
                controller: TextEditingController(text: email),
                enabled: false,
                style: t(14, color: C.mute),
                decoration: fieldDeco(''),
              ),
              _label('Phone (private)'),
              TextField(controller: _phone, keyboardType: TextInputType.phone, style: t(14), decoration: fieldDeco('Optional')),
              _label('Age (private)'),
              TextField(controller: _age, keyboardType: TextInputType.number, style: t(14), decoration: fieldDeco('Optional')),
              _label('My main goal'),
              DropdownButtonFormField<String>(
                initialValue: _goal,
                decoration: fieldDeco(''),
                style: t(14),
                items: [for (final g in _goals) DropdownMenuItem(value: g, child: Text(g))],
                onChanged: (v) => setState(() => _goal = v ?? _goal),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 20,
                child: Center(child: Text(_msg, style: t(12, w: FontWeight.w700, color: _ok ? C.green : C.pink))),
              ),
              const SizedBox(height: 6),
              ElevatedButton(
                onPressed: _busy ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('Save profile', style: t(14, w: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
