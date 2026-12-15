import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const battleSlate = Color(0xFF414B63);
const battleCoral = Color(0xFFF69879);
const battleBlue = Color(0xFF65ACC8);
const shipRed = Color(0xFFFF5E5B);
const shipBlue = Color(0xFF04BDDE);
const battleInk = Color(0xFF302521);

class ShipIllustration extends CustomPainter {
  const ShipIllustration(this.color, this.horizontal, this.selected, this.kind);
  final Color color;
  final bool horizontal, selected;
  final int kind;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    if (!horizontal) {
      c.translate(0, size.height);
      c.rotate(-math.pi / 2);
    }
    final w = horizontal ? size.width : size.height,
        h = horizontal ? size.height : size.width;
    c.translate(3, h * .14);
    c.scale((w - 6) / 160, h * .72 / 40);
    final path = Path();
    switch (kind) {
      case 0:
        path.addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(2, 3, 156, 34),
            const Radius.circular(12),
          ),
        );
      case 1:
        path.moveTo(4, 15);
        path.lineTo(13, 15);
        path.lineTo(13, 4);
        path.lineTo(21, 4);
        path.lineTo(27, 12);
        path.lineTo(104, 12);
        path.cubicTo(104, -1, 119, -1, 119, 12);
        path.lineTo(140, 12);
        path.cubicTo(163, 12, 163, 35, 140, 35);
        path.lineTo(27, 35);
        path.lineTo(21, 39);
        path.lineTo(13, 39);
        path.lineTo(13, 28);
        path.lineTo(4, 26);
        path.close();
      case 2:
        path.moveTo(3, 20);
        path.cubicTo(22, -4, 93, -4, 125, 6);
        path.lineTo(157, 20);
        path.lineTo(125, 34);
        path.cubicTo(93, 44, 22, 44, 3, 20);
        path.close();
      case 3:
        path.moveTo(3, 3);
        path.lineTo(90, 3);
        path.quadraticBezierTo(124, 3, 158, 20);
        path.quadraticBezierTo(124, 37, 90, 37);
        path.lineTo(3, 37);
        path.close();
      default:
        path.moveTo(3, 12);
        path.lineTo(44, 3);
        path.lineTo(60, 9);
        path.lineTo(109, 1);
        path.lineTo(113, 14);
        path.lineTo(157, 19);
        path.lineTo(157, 33);
        path.lineTo(100, 36);
        path.lineTo(32, 38);
        path.lineTo(31, 33);
        path.lineTo(3, 33);
        path.close();
    }
    c.drawPath(
      path.shift(const Offset(1, 2)),
      Paint()..color = const Color(0x29000000),
    );
    c.drawPath(path, Paint()..color = color);
    c.drawPath(
      path,
      Paint()
        ..color = selected ? const Color(0xFFFFE587) : battleInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    c.save();
    c.clipPath(path);
    c.drawPath(
      Path()
        ..moveTo(2, 7)
        ..quadraticBezierTo(70, -2, 157, 13)
        ..lineTo(157, 18)
        ..quadraticBezierTo(65, 6, 2, 14)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
    for (var i = 0; i < 3; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(58, 11 + i * 7, 32, 3.8),
          const Radius.circular(2),
        ),
        Paint()..color = battleInk.withValues(alpha: .48),
      );
    }
    final dark = Paint()..color = battleInk;
    if (kind == 0) {
      for (final y in [12.0, 28.0]) {
        c.drawCircle(Offset(133, y), 6, dark);
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(7, y - 5, 7, 10),
            const Radius.circular(3),
          ),
          dark,
        );
      }
    } else if (kind == 2 || kind == 3) {
      c.drawCircle(Offset(kind == 2 ? 128 : 17, 20), 5.5, dark);
      c.drawLine(
        Offset(kind == 2 ? 128 : 17, 20),
        Offset(kind == 2 ? 141 : 29, 20),
        Paint()
          ..color = battleInk
          ..strokeWidth = 4,
      );
      if (kind == 3) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(115, 14, 16, 12),
            const Radius.circular(2),
          ),
          dark,
        );
        c.drawLine(
          const Offset(126, 20),
          const Offset(143, 20),
          Paint()
            ..color = battleInk
            ..strokeWidth = 3,
        );
      }
    } else if (kind == 4) {
      for (var i = 0; i < 3; i++) {
        final x = 18.0 + i * 13;
        c.drawPath(
          Path()
            ..moveTo(x, 15)
            ..lineTo(x + 8, 23)
            ..lineTo(x + 6, 27)
            ..lineTo(x + 10, 32)
            ..lineTo(x + 5, 32)
            ..lineTo(x + 3, 28)
            ..lineTo(x, 28)
            ..close(),
          dark,
        );
      }
    }
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(covariant ShipIllustration old) =>
      old.color != color ||
      old.horizontal != horizontal ||
      old.selected != selected ||
      old.kind != kind;
}

class ShotMark extends StatelessWidget {
  const ShotMark({super.key, required this.hit, required this.color});
  final bool hit;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .3, end: 1),
    duration: const Duration(milliseconds: 350),
    builder: (context, value, _) => Transform.scale(
      scale: value,
      child: CustomPaint(painter: _ShotPainter(hit, color)),
    ),
  );
}

class _ShotPainter extends CustomPainter {
  const _ShotPainter(this.hit, this.color);
  final bool hit;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    if (hit) {
      final gold = Paint()..color = const Color(0xFFFFC400);
      c.drawPath(
        Path()
          ..moveTo(w * .48, h * .12)
          ..lineTo(w * .88, h * .43)
          ..lineTo(w * .68, h * .88)
          ..lineTo(w * .15, h * .62)
          ..close(),
        Paint()..color = const Color(0xFFFF8B16),
      );
      c.drawPath(
        Path()
          ..moveTo(w * .5, h * .21)
          ..lineTo(w * .8, h * .5)
          ..lineTo(w * .5, h * .81)
          ..lineTo(w * .2, h * .5)
          ..close(),
        gold,
      );
      c.drawRect(Rect.fromLTWH(w * .08, h * .15, w * .12, h * .12), gold);
      c.drawRect(Rect.fromLTWH(w * .8, h * .76, w * .1, h * .1), gold);
    } else {
      final p = Paint()
        ..color = color
        ..strokeWidth = w * .14
        ..strokeCap = StrokeCap.square;
      c.drawLine(Offset(w * .3, h * .3), Offset(w * .7, h * .7), p);
      c.drawLine(Offset(w * .7, h * .3), Offset(w * .3, h * .7), p);
    }
  }

  @override
  bool shouldRepaint(covariant _ShotPainter old) =>
      old.hit != hit || old.color != color;
}

class BattleCannon extends StatelessWidget {
  const BattleCannon({super.key, required this.coral});
  final bool coral;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _CannonPainter(coral));
}

class _CannonPainter extends CustomPainter {
  const _CannonPainter(this.coral);
  final bool coral;
  @override
  void paint(Canvas c, Size s) {
    final side = math.min(s.width, s.height);
    c.translate((s.width - side) / 2, (s.height - side) / 2);
    c.scale(side / 100);
    c.drawCircle(
      const Offset(54, 57),
      40,
      Paint()..color = const Color(0x22000000),
    );
    c.drawCircle(const Offset(50, 50), 38, Paint()..color = battleInk);
    c.drawCircle(
      const Offset(50, 50),
      30,
      Paint()..color = coral ? shipRed : shipBlue,
    );
    final barrel = RRect.fromRectAndRadius(
      const Rect.fromLTWH(30, 18, 40, 61),
      const Radius.circular(14),
    );
    c.drawRRect(barrel, Paint()..color = const Color(0xFF4C4C4C));
    c.drawRRect(
      barrel,
      Paint()
        ..color = battleInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    c.drawOval(const Rect.fromLTWH(30, 13, 40, 23), Paint()..color = battleInk);
    c.drawOval(
      const Rect.fromLTWH(36, 17, 28, 12),
      Paint()..color = const Color(0xFF242424),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(37, 40, 9, 25),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF808080),
    );
  }

  @override
  bool shouldRepaint(covariant _CannonPainter old) => old.coral != coral;
}
