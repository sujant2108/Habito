import 'package:flutter/material.dart';

class BearPainter extends CustomPainter {
  final bool purple;
  BearPainter(this.purple);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final ear = Paint()..color = purple ? const Color(0xFF8F86EE) : const Color(0xFFF27A1A);
    final head = Paint()..color = purple ? const Color(0xFF9C93F5) : const Color(0xFFF58A2C);
    final muzzle = Paint()..color = purple ? const Color(0xFFD6D1FB) : const Color(0xFFFFD9AE);
    final dark = Paint()..color = purple ? const Color(0xFF2D2A5A) : const Color(0xFF3A2A2A);

    final le = purple ? const Offset(22, 24) : const Offset(24, 26);
    final re = purple ? const Offset(78, 24) : const Offset(76, 26);
    canvas.drawCircle(le, 14, ear);
    canvas.drawCircle(re, 14, ear);
    if (!purple) {
      final inner = Paint()..color = const Color(0xFFFFC48C);
      canvas.drawCircle(le, 7, inner);
      canvas.drawCircle(re, 7, inner);
    }
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 56), width: 80, height: 72), head);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 68), width: 36, height: 26), muzzle);
    canvas.drawCircle(const Offset(36, 52), 4.5, dark);
    canvas.drawCircle(const Offset(64, 52), 4.5, dark);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 62), width: 12, height: 8), dark);
    final mouth = Path()
      ..moveTo(44, 72)
      ..quadraticBezierTo(50, 77, 56, 72);
    canvas.drawPath(
        mouth,
        Paint()
          ..color = dark.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant BearPainter old) => old.purple != purple;
}

class FrogPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 110);
    final leaf = Path()
      ..moveTo(10, 40)
      ..quadraticBezierTo(50, -20, 92, 18)
      ..quadraticBezierTo(70, 52, 10, 40)
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF46B860));
    final vein = Path()
      ..moveTo(12, 40)
      ..quadraticBezierTo(50, 10, 90, 20);
    canvas.drawPath(
        vein,
        Paint()
          ..color = const Color(0xFF2F9A49)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 78), width: 72, height: 60),
        Paint()..color = const Color(0xFF4FCF6A));
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(34, 54), 11, white);
    canvas.drawCircle(const Offset(66, 54), 11, white);
    final pupil = Paint()..color = const Color(0xFF1D3A2A);
    canvas.drawCircle(const Offset(35, 55), 5.5, pupil);
    canvas.drawCircle(const Offset(65, 55), 5.5, pupil);
    final mouth = Path()
      ..moveTo(34, 76)
      ..quadraticBezierTo(50, 94, 66, 76)
      ..close();
    canvas.drawPath(mouth, Paint()..color = const Color(0xFFD93A52));
    final cheek = Paint()..color = const Color(0xB3FF9AA8);
    canvas.drawCircle(const Offset(24, 70), 5, cheek);
    canvas.drawCircle(const Offset(76, 70), 5, cheek);
  }

  @override
  bool shouldRepaint(covariant FrogPainter old) => false;
}

class Bear extends StatelessWidget {
  final double size;
  final bool purple;
  const Bear({super.key, this.size = 60, this.purple = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: BearPainter(purple)),
      );
}

class Frog extends StatelessWidget {
  final double width;
  const Frog({super.key, this.width = 90});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 1.1,
        child: CustomPaint(painter: FrogPainter()),
      );
}
