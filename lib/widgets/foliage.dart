/// Thicket's own drawings, all made from the leaf in its logo.
///
///   [Foliage]      a thicket growing along the bottom of a panel
///   [Sprig]        today's jobs as leaves on a stem, filling in as they're done
///   [LeafGauge]    how long until care is due, as a leaf that drains
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../styles/app_theme.dart';

/// The logo's leaf, standing on [base] and pointing along [angle] (0 is
/// straight up, positive leans right). [width] is relative to its length.
Path leafPath(
  Offset base,
  double length, {
  double angle = 0,
  double width = 0.48,
}) {
  final w = length * width * 2 / 3;
  final path =
      Path()
        ..moveTo(0, 0)
        ..cubicTo(-w, -length * 0.24, -w, -length * 0.8, 0, -length)
        ..cubicTo(w, -length * 0.8, w, -length * 0.24, 0, 0)
        ..close();
  return path.transform(
    (Matrix4.translationValues(base.dx, base.dy, 0)..rotateZ(angle)).storage,
  );
}

/// Leaves rising from the bottom edge, thickest at the right. Purely
/// decoration: it is drawn behind text, so it stays low and close in tone.
class Foliage extends StatelessWidget {
  final Color color;

  /// How far up the leaves reach, 0 to 1.
  final double growth;

  const Foliage({super.key, required this.color, this.growth = 1});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _FoliagePainter(color, growth),
      ),
    ),
  );
}

class _FoliagePainter extends CustomPainter {
  final Color color;
  final double growth;

  _FoliagePainter(this.color, this.growth);

  /// (x across, length against the panel's height, lean, strength)
  static const _leaves = [
    (1.02, 0.98, -0.62, 0.35),
    (0.80, 0.74, -0.30, 0.35),
    (0.98, 0.86, -0.12, 0.55),
    (0.66, 0.46, -0.42, 0.40),
    (0.88, 0.62, 0.22, 0.75),
    (0.76, 0.42, 0.36, 0.60),
    (1.00, 0.54, -0.50, 1.00),
    (0.55, 0.26, -0.30, 0.45),
    (0.84, 0.36, -0.46, 0.90),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    // Leaves keep their proportions on wide and on short panels alike.
    final unit = math.min(size.height, size.width * 0.62);
    for (final (x, length, lean, strength) in _leaves) {
      canvas.drawPath(
        leafPath(
          Offset(size.width * x, size.height + unit * 0.06),
          unit * length * growth,
          angle: lean,
          width: 0.5,
        ),
        Paint()..color = color.withValues(alpha: color.a * strength),
      );
    }
  }

  @override
  bool shouldRepaint(_FoliagePainter old) =>
      old.color != color || old.growth != growth;
}

/// A stem with one leaf for each of today's jobs. Done ones are filled in, so
/// the sprig comes into leaf over the day.
class Sprig extends StatelessWidget {
  final int done;
  final int total;
  final Color color;
  final double height;

  const Sprig({
    super.key,
    required this.done,
    required this.total,
    required this.color,
    this.height = 46,
  });

  /// More leaves than this can't be told apart, so each stands for several.
  static const _most = 14;

  @override
  Widget build(BuildContext context) {
    final leaves = total.clamp(1, _most);
    final filled = total == 0 ? 0.0 : done * leaves / total;
    return Semantics(
      label: '$done of $total done',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: filled),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder:
            (context, value, _) => CustomPaint(
              size: Size(double.infinity, height),
              painter: _SprigPainter(leaves, value, color),
            ),
      ),
    );
  }
}

class _SprigPainter extends CustomPainter {
  final int leaves;
  final double filled;
  final Color color;

  _SprigPainter(this.leaves, this.filled, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final leaf = size.height * 0.56;
    // Spaced as a real stem is: closer when there are many, never far apart.
    final step = math.min(
      leaf * 0.86,
      (size.width - leaf * 1.2) / math.max(leaves, 1),
    );
    // One or two leaves still need enough stem to look like a cutting.
    final end = math.max(step * leaves + leaf * 0.2, leaf * 2.1);
    final middle = size.height * 0.56;
    double stemY(double x) =>
        middle + math.sin(x / math.max(end, 1) * math.pi) * -size.height * 0.07;

    final line =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;

    final stem = Path()..moveTo(1, stemY(0));
    for (var x = 4.0; x <= end; x += 4) {
      stem.lineTo(x, stemY(x));
    }
    canvas.drawPath(stem, line);

    for (var i = 0; i < leaves; i++) {
      // The last leaf is the tip, unless it is the only one.
      final last = i == leaves - 1 && leaves > 1;
      final x = last ? end : (leaves < 3 ? leaf * 1.1 : step * (i + 0.7));
      final up = i.isEven;
      final path = leafPath(
        Offset(x, stemY(x)),
        leaf,
        angle: last ? math.pi / 2 : (up ? 0.72 : math.pi - 0.72),
        width: 0.56,
      );
      final amount = (filled - i).clamp(0.0, 1.0);
      if (amount > 0) {
        canvas.drawPath(
          path,
          Paint()..color = color.withValues(alpha: color.a * amount),
        );
      }
      canvas.drawPath(
        path,
        line..color = color.withValues(alpha: color.a * (0.5 + amount / 2)),
      );
    }
  }

  @override
  bool shouldRepaint(_SprigPainter old) =>
      old.leaves != leaves || old.filled != filled || old.color != color;
}

/// A leaf that is full just after care was given and drains until it is due
/// again. [level] runs from 1 to 0.
class LeafGauge extends StatelessWidget {
  final double level;
  final Color color;
  final IconData icon;
  final double size;

  const LeafGauge({
    super.key,
    required this.level,
    required this.color,
    required this.icon,
    this.size = 74,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: level.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder:
          (context, value, child) => CustomPaint(
            size: Size(size * 0.74, size),
            painter: _GaugePainter(value, color, context.palette.card),
            child: child,
          ),
      child: SizedBox(
        width: size * 0.74,
        height: size,
        child: Align(
          alignment: const Alignment(0, 0.16),
          child: Icon(icon, size: size * 0.29, color: context.palette.ink),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double level;
  final Color color;
  final Color empty;

  _GaugePainter(this.level, this.color, this.empty);

  @override
  void paint(Canvas canvas, Size size) {
    final path = leafPath(
      Offset(size.width / 2, size.height - 1),
      size.height - 2,
      width: 0.96,
    );
    // The curve is wider than the box it is laid out in.
    final box = path.getBounds();
    canvas.drawPath(path, Paint()..color = empty);
    canvas.save();
    canvas.clipPath(path);
    final top = size.height * (1 - level);
    canvas.drawRect(
      Rect.fromLTRB(box.left, top, box.right, size.height),
      Paint()..color = color.withValues(alpha: 0.32),
    );
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.level != level || old.color != color || old.empty != empty;
}

/// The deep green panel behind a screen's opening words. Text on it is
/// [Palette.onCanopy]. One corner is cut like a leaf's.
class CanopyPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final double growth;

  const CanopyPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = const BorderRadius.only(
      bottomRight: Radius.circular(64),
    ),
    this.growth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: borderRadius,
      child: ColoredBox(
        color: p.canopy,
        child: Stack(
          children: [
            Positioned.fill(
              child: Foliage(color: p.canopyLeaf, growth: growth),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}
