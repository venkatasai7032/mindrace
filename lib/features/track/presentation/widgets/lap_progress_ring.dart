import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The lap ring on the Track screen: a thin arc plus a centred label (`2/3`).
///
/// Hand-painted instead of using a chart package: it is 40 lines, it costs no
/// dependency, and it repaints only when the numbers change — which on a ₹8,000
/// phone is the difference between "smooth" and "sticky".
class LapProgressRing extends StatelessWidget {
  const LapProgressRing({
    super.key,
    required this.progress,
    required this.label,
    this.size = 92,
    this.strokeWidth = 8,
    this.color,
  });

  /// 0.0–1.0.
  final double progress;

  /// Text in the middle, e.g. `2/3`.
  final String label;

  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color progressColor = color ?? theme.colorScheme.primary;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(
              progress: progress,
              trackColor: theme.dividerColor,
              progressColor: progressColor,
              strokeWidth: strokeWidth,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    final double safeProgress = progress.isNaN ? 0 : progress.clamp(0.0, 1.0);
    if (safeProgress <= 0) return;

    final Paint arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = progressColor;
    canvas.drawArc(rect, -math.pi / 2, safeProgress * 2 * math.pi, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
