import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import 'foliage.dart';

/// A polished empty-state placeholder: icon in a soft circle, a title,
/// supporting copy, and an optional call-to-action — instead of a single
/// plain line of centered text floating in dead space.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Center within the available space, but fall back to scrolling if that
    // space is shorter than the content (small screens, or when a segmented
    // control/keyboard shrinks the area) instead of overflowing.
    return LayoutBuilder(
      builder:
          (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The subject growing out of the logo's three leaves.
                    SizedBox(
                      width: 150,
                      height: 104,
                      child: CustomPaint(
                        painter: _ThreeLeaves(p.canopy, p.canopyLeaf),
                        child: Align(
                          alignment: const Alignment(0, 0.28),
                          child: Icon(icon, size: 34, color: p.onCanopy),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      title,
                      style: AppTheme.plantNameStyle(context, size: 24),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: p.inkSoft,
                      ),
                    ),
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: onAction,
                        child: Text(actionLabel!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _ThreeLeaves extends CustomPainter {
  final Color front;
  final Color back;

  _ThreeLeaves(this.front, this.back);

  @override
  void paint(Canvas canvas, Size size) {
    final foot = Offset(size.width / 2, size.height);
    final h = size.height;
    final side = Paint()..color = back.withValues(alpha: 0.5);
    for (final lean in const [-0.85, 0.85]) {
      canvas.drawPath(leafPath(foot, h * 0.86, angle: lean, width: 0.6), side);
    }
    canvas.drawPath(leafPath(foot, h, width: 0.86), Paint()..color = front);
  }

  @override
  bool shouldRepaint(_ThreeLeaves old) =>
      old.front != front || old.back != back;
}
