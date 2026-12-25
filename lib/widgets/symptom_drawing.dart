import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'foliage.dart';

/// What a plant in trouble looks like.
enum Symptom {
  yellow,
  crispy,
  drooping,
  spots,
  curling,
  dropping,
  leggy,
  mushy,
  stunted,
}

/// A drawing of a [Symptom], so it can be recognised rather than read about.
class SymptomDrawing extends StatelessWidget {
  final Symptom symptom;

  const SymptomDrawing(this.symptom, {super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: _SymptomPainter(symptom)),
    ),
  );
}

/// Drawn on a 100 x 100 grid. The colors are a plant's, so they are the same
/// in light and dark mode.
class _SymptomPainter extends CustomPainter {
  final Symptom symptom;

  _SymptomPainter(this.symptom);

  static const _green = Color(0xFF4C9A6B);
  static const _deep = Color(0xFF2E6B4F);
  static const _yellow = Color(0xFFE0B544);
  static const _brown = Color(0xFF8B5B36);
  static const _pot = Color(0xFFBE7550);
  static const _rim = Color(0xFFA5613F);

  late Canvas _c;

  void _fill(Path path, Color color) =>
      _c.drawPath(path, Paint()..color = color);

  void _line(Path path, Color color, [double width = 2.6]) => _c.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width,
  );

  Path _leaf(
    double x,
    double y,
    double length,
    double angle, [
    double w = 0.6,
  ]) => leafPath(Offset(x, y), length, angle: angle, width: w);

  void _vein(double x, double y, double length, double angle, Color color) {
    final d = Offset(math.sin(angle), -math.cos(angle));
    final from = Offset(x, y);
    _line(
      Path()
        ..moveTo(x, y)
        ..lineTo(from.dx + d.dx * length, from.dy + d.dy * length),
      color,
      1.8,
    );
  }

  void _drawPot([double top = 70]) {
    _fill(
      Path()
        ..moveTo(33, top + 4)
        ..lineTo(67, top + 4)
        ..lineTo(62.5, 93)
        ..quadraticBezierTo(62, 96, 59, 96)
        ..lineTo(41, 96)
        ..quadraticBezierTo(38, 96, 37.5, 93)
        ..close(),
      _pot,
    );
    _c.drawRRect(
      RRect.fromLTRBR(30, top, 70, top + 8, const Radius.circular(2.5)),
      Paint()..color = _rim,
    );
  }

  /// One big leaf, leaning, with a stalk: the close-up most symptoms need.
  static const _x = 30.0, _y = 82.0, _len = 78.0, _lean = 0.62;

  Path _bigLeaf(Color color) {
    final leaf = _leaf(_x, _y, _len, _lean, 0.74);
    _line(
      Path()
        ..moveTo(_x, _y)
        ..lineTo(_x - 9, _y + 12),
      _deep,
      3.4,
    );
    _fill(leaf, color);
    return leaf;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    switch (symptom) {
      case Symptom.yellow:
        final leaf = _bigLeaf(_yellow);
        // The veins keep their green longest.
        canvas.save();
        canvas.clipPath(leaf);
        _fill(
          _leaf(_x, _y, _len * 0.9, _lean, 0.26),
          _green.withValues(alpha: 0.75),
        );
        canvas.restore();
        _vein(_x, _y, _len * 0.86, _lean, _deep);
      case Symptom.crispy:
        final leaf = _bigLeaf(_green);
        canvas.save();
        canvas.clipPath(leaf);
        canvas.translate(_x, _y);
        canvas.rotate(_lean);
        final edge = Path()..moveTo(-40, -100);
        edge.lineTo(-40, -44);
        var up = true;
        for (var x = -32.0; x <= 40; x += 6) {
          edge.lineTo(x, (up ? -52 : -46) - (18 - x.abs()).clamp(0, 18) * 0.5);
          up = !up;
        }
        edge.lineTo(40, -100);
        _fill(edge..close(), _brown);
        canvas.restore();
        _vein(_x, _y, _len * 0.62, _lean, _deep);
      case Symptom.spots:
        _bigLeaf(_green);
        _vein(_x, _y, _len * 0.86, _lean, _deep);
        for (final (x, y, r) in const [
          (50.0, 38.0, 6.5),
          (65.0, 46.0, 5.0),
          (44.0, 56.0, 4.2),
          (64.0, 29.0, 4.0),
          (55.0, 63.0, 3.6),
        ]) {
          canvas.drawCircle(Offset(x, y), r + 2, Paint()..color = _yellow);
          canvas.drawCircle(Offset(x, y), r, Paint()..color = _brown);
        }
      case Symptom.curling:
        // The far half, and the near edge rolled in over it.
        _line(
          Path()
            ..moveTo(28, 86)
            ..lineTo(22, 95),
          _deep,
          3.4,
        );
        _fill(
          Path()
            ..moveTo(28, 86)
            ..cubicTo(10, 62, 20, 26, 62, 10)
            ..cubicTo(82, 6, 86, 22, 74, 28)
            ..cubicTo(56, 34, 58, 66, 28, 86)
            ..close(),
          _deep,
        );
        _fill(
          Path()
            ..moveTo(28, 86)
            ..cubicTo(22, 62, 34, 30, 74, 28)
            ..cubicTo(88, 34, 80, 48, 68, 46)
            ..cubicTo(52, 46, 52, 74, 28, 86)
            ..close(),
          _green,
        );
      case Symptom.drooping:
        for (final side in const [-1.0, 1.0]) {
          final x = 50 + side * 27;
          _line(
            Path()
              ..moveTo(50, 70)
              ..cubicTo(50, 28, x, 22, x, 44),
            _deep,
          );
          _fill(_leaf(x, 42, 36, math.pi - side * 0.12), _green);
        }
        _line(
          Path()
            ..moveTo(50, 70)
            ..cubicTo(48, 34, 58, 18, 63, 30),
          _deep,
        );
        _fill(_leaf(63, 28, 30, math.pi - 0.25), _green);
        _drawPot();
      case Symptom.dropping:
        _line(
          Path()
            ..moveTo(50, 70)
            ..quadraticBezierTo(47, 40, 51, 14),
          _deep,
        );
        _fill(_leaf(49, 36, 28, 0.95), _green);
        _fill(_leaf(51, 17, 24, -0.8), _green);
        _line(
          Path()
            ..moveTo(48.5, 50)
            ..lineTo(41, 46),
          _deep,
        );
        _fill(_leaf(27, 66, 25, -2.5), _yellow);
        _fill(_leaf(2, 95, 27, 1.42), _yellow);
        _fill(_leaf(98, 94, 25, -1.4), _green);
        _drawPot();
      case Symptom.leggy:
        _line(
          Path()
            ..moveTo(50, 70)
            ..cubicTo(44, 48, 60, 34, 78, 6),
          _deep,
        );
        _fill(_leaf(50, 57, 15, -1.1), _green);
        _fill(_leaf(53, 42, 14, 1.35), _green);
        _fill(_leaf(63, 27, 14, -1.0), _green);
        _fill(_leaf(78, 8, 16, 0.9), _green);
        _drawPot();
      case Symptom.mushy:
        _line(
          Path()
            ..moveTo(50, 72)
            ..cubicTo(49, 58, 52, 50, 62, 44),
          _brown,
          11,
        );
        _line(
          Path()
            ..moveTo(62, 44)
            ..cubicTo(72, 38, 78, 32, 82, 26),
          _deep,
          7,
        );
        _fill(_leaf(80, 30, 26, -0.5), _green);
        _fill(_leaf(82, 27, 24, 2.2), _yellow);
        _fill(_leaf(66, 42, 26, -0.95), _yellow);
        _drawPot();
      case Symptom.stunted:
        _line(
          Path()
            ..moveTo(50, 70)
            ..lineTo(50, 58),
          _deep,
        );
        _fill(_leaf(50, 60, 17, -0.9), _green);
        _fill(_leaf(50, 60, 17, 0.9), _green);
        // Where it should have been by now.
        final hoped =
            Paint()
              ..color = _deep.withValues(alpha: 0.5)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeCap = StrokeCap.round;
        for (final path in [
          _leaf(50, 44, 34, -0.75),
          _leaf(50, 44, 34, 0.75),
          _leaf(50, 34, 28, 0),
        ]) {
          for (final metric in path.computeMetrics()) {
            for (var d = 0.0; d < metric.length; d += 6) {
              canvas.drawPath(metric.extractPath(d, d + 2.6), hoped);
            }
          }
        }
        _drawPot();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SymptomPainter old) => old.symptom != symptom;
}
