import 'package:flutter/material.dart';
import '../theme.dart';
import '../util.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final Color color;
  final bool shadow;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.onLongPress,
    this.radius = 22,
    this.color = Colors.white,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(color: color, borderRadius: r, boxShadow: shadow ? softShadow : null),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color bg;
  final Color fg;
  const PillButton(this.label, {super.key, this.onTap, this.bg = Colors.black, this.fg = Colors.white});

  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(label, style: t(12, w: FontWeight.w800, color: fg)),
          ),
        ),
      );
}

class RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool badge;
  final String label;
  final Widget? custom; // optional picture instead of an icon
  const RoundBtn(this.icon, this.onTap,
      {super.key, this.badge = false, this.label = '', this.custom});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .35), shape: BoxShape.circle),
              child: custom ?? Icon(icon, color: Colors.white, size: 19),
            ),
            if (badge)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(color: Color(0xFFFF4B5C), shape: BoxShape.circle)),
              ),
          ]),
        ),
      );
}

class BottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const BottomNav({super.key, required this.index, required this.onTap});

  static const _items = [
    (Icons.home_rounded, 'Home'),
    (Icons.bar_chart_rounded, 'Tracker'),
    (Icons.checklist_rounded, 'Habits'),
    (Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: Color(0x2E645AB4), blurRadius: 20, offset: Offset(0, 6))],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: i == index ? C.lav : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(_items[i].$1, size: 21, color: i == index ? Colors.black : const Color(0xFF666666)),
                      const SizedBox(height: 2),
                      Text(_items[i].$2,
                          style: t(11,
                              w: FontWeight.w700,
                              color: i == index ? Colors.black : const Color(0xFF666666))),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Simple number prompt used for sleep hours, exercise km etc.
Future<double?> askNumber(BuildContext c, String title, double initial, {String hint = ''}) {
  final ctl = TextEditingController(text: initial == 0 ? '' : fmtNum(initial));
  return showDialog<double>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: t(16, w: FontWeight.w800)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        style: t(14),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: fieldDeco(hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, double.tryParse(ctl.text.trim())),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

InputDecoration fieldDeco(String hint, {Widget? suffix, bool error = false}) => InputDecoration(
      hintText: hint,
      hintStyle: t(14, color: const Color(0xFFB4B4C6)),
      filled: true,
      fillColor: C.field,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: error ? C.pink : Colors.transparent, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: error ? C.pink : const Color(0xFFA89CF0), width: 1.5),
      ),
    );

/// The buddy robot face (white rounded head, dark visor, cyan eyes, green antenna dot).
/// Drawn in code, so it needs no image file and stays sharp at any size.
class BuddyPic extends StatelessWidget {
  final double size;
  const BuddyPic({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final s = size;
    final headW = s * .56, headH = s * .46;
    final visW = s * .44, visH = s * .25;
    final eye = s * .085;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        // purple disc with the white ring
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF8576EA), Color(0xFF7061DB)],
            ),
            border: Border.all(color: Colors.white, width: s * .045),
          ),
        ),
        // head
        Container(
          width: headW,
          height: headH,
          decoration: BoxDecoration(
            color: const Color(0xFFF6F6FF),
            borderRadius: BorderRadius.circular(s * .15),
          ),
        ),
        // visor
        Container(
          width: visW,
          height: visH,
          decoration: BoxDecoration(
            color: const Color(0xFF14173F),
            borderRadius: BorderRadius.circular(visH / 2),
          ),
        ),
        // eyes
        for (final dx in [-1.0, 1.0])
          Transform.translate(
            offset: Offset(dx * s * .085, 0),
            child: Container(
              width: eye,
              height: eye,
              decoration: const BoxDecoration(color: Color(0xFF18D8FF), shape: BoxShape.circle),
            ),
          ),
        // antenna light
        Transform.translate(
          offset: Offset(headW / 2 - s * .06, -headH / 2 - s * .01),
          child: Container(
            width: s * .09,
            height: s * .09,
            decoration: const BoxDecoration(color: Color(0xFF5BE38F), shape: BoxShape.circle),
          ),
        ),
      ]),
    );
  }
}
