import 'dart:math';

import 'package:flutter/material.dart';

/// Circular accuracy gauge — research.md R6.
///
/// Background ring + foreground arc proportional to [accuracy].
/// Renders `—` in the centre when [accuracy] is null (zero-state).
class AccuracyGauge extends StatelessWidget {
  const AccuracyGauge({super.key, required this.accuracy});

  /// Value in `[0, 1]`, or `null` when there are no answers yet.
  final double? accuracy;

  static const double _strokeWidth = 14;
  static const double _minSize = 140;
  static const double _maxSize = 220;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth
            .clamp(_minSize, _maxSize)
            .toDouble();
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _GaugePainter(
                  value: accuracy ?? 0,
                  background: theme.colorScheme.surfaceContainerHighest,
                  foreground: theme.colorScheme.primary,
                  strokeWidth: _strokeWidth,
                ),
              ),
              Text(
                accuracy == null
                    ? '—'
                    : '${(accuracy! * 100).round()}%',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.value,
    required this.background,
    required this.foreground,
    required this.strokeWidth,
  });

  final double value;
  final Color background;
  final Color foreground;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = background
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, bgPaint);

    final clamped = value.clamp(0.0, 1.0);
    if (clamped > 0) {
      final fgPaint = Paint()
        ..color = foreground
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      const startAngle = -pi / 2; // 12 o'clock
      final sweep = clamped * 2 * pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.value != value ||
      old.background != background ||
      old.foreground != foreground ||
      old.strokeWidth != strokeWidth;
}
