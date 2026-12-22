import 'package:flutter/material.dart';

import '../theme.dart';
import '../util.dart';
import 'common.dart';

/// Bottom sheet: name the group, tick several friends, create.
/// Returns true when a group was created.
Future<bool?> showNewGroupSheet(BuildContext context, List<Map<String, dynamic>> friends) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _NewGroup(friends: friends),
  );
}

class _NewGroup extends StatefulWidget {
  final List<Map<String, dynamic>> friends;
  const _NewGroup({required this.friends});
  @override
  State<_NewGroup> createState() => _NewGroupState();
}

class _NewGroupState extends State<_NewGroup> {
  final _name = TextEditingController();
  final Set<String> _picked = {};
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _err = 'Give the group a name');
      return;
    }
    if (_picked.isEmpty) {
      setState(() => _err = 'Pick at least one friend');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await sb.rpc('create_group', params: {'p_name': _name.text.trim(), 'p_members': _picked.toList()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = errText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: h * .8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                  width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E0F0), borderRadius: BorderRadius.circular(4))),
            ),
            const SizedBox(height: 14),
            Text('New group', style: t(18, w: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: 40,
              style: t(14),
              decoration: fieldDeco('Group name', error: _err == 'Give the group a name').copyWith(counterText: ''),
            ),
            const SizedBox(height: 12),
            Text('Add friends  (${_picked.length} selected)', style: t(12, w: FontWeight.w800, color: C.mute)),
            const SizedBox(height: 6),
            Flexible(
              child: widget.friends.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text('Add some friends first, then make a group.', style: t(12, color: C.mute)),
                    )
                  : ListView(shrinkWrap: true, children: [
                      for (final f in widget.friends)
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() {
                            final id = f['id'].toString();
                            _picked.contains(id) ? _picked.remove(id) : _picked.add(id);
                            _err = null;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(color: Color(0xFFF1F0FB), shape: BoxShape.circle),
                                child: Center(child: Text('${f['avatar']}', style: const TextStyle(fontSize: 20))),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${f['name']}', style: t(14, w: FontWeight.w800)),
                                  Text('@${f['username']}', style: t(11, color: C.mute)),
                                ]),
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: _picked.contains(f['id'].toString()) ? C.indigo : Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: _picked.contains(f['id'].toString()) ? C.indigo : const Color(0xFFD5D3E6), width: 2),
                                ),
                                child: _picked.contains(f['id'].toString())
                                    ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                                    : null,
                              ),
                            ]),
                          ),
                        ),
                    ]),
            ),
            if (_err != null && _err != 'Give the group a name')
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(_err!, style: t(12, color: C.pink))),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: _busy ? null : _create,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(18)),
                  child: Center(
                    child: Text(_busy ? 'Creating...' : 'Create group', style: t(14, w: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
