import 'dart:math';

import 'package:material_ui/material_ui.dart';

class FoodWheel extends StatefulWidget {
  const FoodWheel({super.key, required this.foods});
  final List<String> foods;
  @override
  State<FoodWheel> createState() => _FoodWheelState();
}

class _FoodWheelState extends State<FoodWheel>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  Animation<double> _rotation = const AlwaysStoppedAnimation(0);
  double _end = 0;
  int? _chosen;
  bool _spinning = false;

  Future<void> _spin() async {
    if (_spinning || widget.foods.isEmpty) return;
    final index = Random().nextInt(widget.foods.length);
    final target = -(index + 0.5) * 2 * pi / widget.foods.length;
    final begin = _end;
    _end = begin + 8 * pi + ((target - begin) % (2 * pi));
    _rotation = Tween<double>(
      begin: begin,
      end: _end,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    setState(() {
      _spinning = true;
      _chosen = null;
    });
    try {
      await _controller.forward(from: 0).orCancel;
      if (mounted) {
        setState(() {
          _spinning = false;
          _chosen = index;
        });
      }
    } on TickerCanceled {
      // The screen was closed during the animation.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Icon(Icons.arrow_drop_down, size: 36, color: Color(0xFF6B2840)),
      SizedBox(
        width: 280,
        height: 280,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, child) =>
              Transform.rotate(angle: _rotation.value, child: child),
          child: CustomPaint(painter: _WheelPainter(widget.foods)),
        ),
      ),
      const SizedBox(height: 24),
      Text(
        _chosen == null
            ? (_spinning ? 'Đang chọn món…' : 'Để chiếc vòng chọn giúp bạn')
            : 'Hôm nay ăn ${widget.foods[_chosen!]}!',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _spinning ? null : _spin,
        icon: const Icon(Icons.refresh),
        label: Text(_spinning ? 'Đang quay…' : 'Quay ngay'),
      ),
    ],
  );
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.foods);
  final List<String> foods;
  static const _colors = [
    Color(0xFFF4B7C3),
    Color(0xFFF9D7A5),
    Color(0xFFBAD8C0),
    Color(0xFFD1C7EA),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final sector = 2 * pi / foods.length;
    for (var i = 0; i < foods.length; i++) {
      final start = -pi / 2 + i * sector;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sector,
        true,
        Paint()..color = _colors[i % _colors.length],
      );
      final text = TextPainter(
        text: TextSpan(
          text: foods[i],
          style: const TextStyle(
            color: Color(0xFF3E2730),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: radius * 0.62);
      final angle = start + sector / 2;
      text.paint(
        canvas,
        center +
            Offset(cos(angle), sin(angle)) * radius * 0.62 -
            Offset(text.width / 2, text.height / 2),
      );
    }
    canvas.drawCircle(center, 14, Paint()..color = const Color(0xFFFFF8F5));
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      oldDelegate.foods != foods;
}
