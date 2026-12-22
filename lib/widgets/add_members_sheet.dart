import 'package:flutter/material.dart';

import '../theme.dart';
import '../util.dart';

/// Group admin picks more of their friends to add. Returns true when members were added.
Future<bool?> showAddMembersSheet(BuildContext context, String groupId, Set<String> existing) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _AddMembers(groupId: groupId, existing: existing),
  );
}

class _AddMembers extends StatefulWidget {
  final String groupId;
  final Set<String> existing;
  const _AddMembers({required this.groupId, required this.existing});
  @override
  State<_AddMembers> createState() => _AddMembersState();
}

class _AddMembersState extends State<_AddMembers> {
  List<Map<String, dynamic>> _friends = [];
  final Set<String> _picked = {};
  bool _loading = true;
  bool _busy = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await sb.rpc('my_friends') as List;
      final all = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) {
        setState(() {
          _friends = all.where((f) => !widget.existing.contains('${f['id']}')).toList();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = errText(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _add() async {
    if (_picked.isEmpty) {
      setState(() => _err = 'Pick at least one friend');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await sb.rpc('add_group_members', params: {'p_group': widget.groupId, 'p_members': _picked.toList()});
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
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: h * .8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
                width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E0F0), borderRadius: BorderRadius.circular(4))),
          ),
          const SizedBox(height: 14),
          Text('Add members', style: t(18, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Your friends who are not in this group yet  (${_picked.length} selected)', style: t(11, color: C.mute)),
          const SizedBox(height: 8),
          Flexible(
            child: _loading
                ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                : _friends.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text('All your friends are already in this group. Add more friends from the Friends tab first.',
                            style: t(12, color: C.mute)),
                      )
                    : ListView(shrinkWrap: true, children: [
                        for (final f in _friends)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              final id = '${f['id']}';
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
                                    color: _picked.contains('${f['id']}') ? C.indigo : Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _picked.contains('${f['id']}') ? C.indigo : const Color(0xFFD5D3E6), width: 2),
                                  ),
                                  child: _picked.contains('${f['id']}') ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                                ),
                              ]),
                            ),
                          ),
                      ]),
          ),
          if (_err != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_err!, style: t(12, color: C.pink))),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: (_busy || _friends.isEmpty) ? null : _add,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(color: _friends.isEmpty ? const Color(0xFFD9D8E6) : Colors.black, borderRadius: BorderRadius.circular(18)),
                child: Center(
                  child: Text(_busy ? 'Adding...' : 'Add to group', style: t(14, w: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
