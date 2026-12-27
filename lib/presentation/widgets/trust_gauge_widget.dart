import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Smooth animated radial Trust Score Gauge (0-100) with subtle arc glow
/// and a visual marker tick indicating the user's custom Freeze Trigger Score.
class TrustGaugeWidget extends StatelessWidget {
  const TrustGaugeWidget({
    super.key,
    required this.score,
    this.freezeThreshold = 40.0,
    this.size = 220,
  });

  final double score;
  final double freezeThreshold;
  final double size;

  @override
  Widget build(BuildContext context) {
    final clamped = score.clamp(0.0, 100.0);
    final accent = AppColors.forTrustScore(clamped);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SizedBox(
      width: size,
      height: size * 0.68,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: clamped, end: clamped),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            builder: (_, val, __) => CustomPaint(
              size: Size(size, size * 0.68),
              painter: _SemiGaugePainter(
                progress: val / 100.0,
                thresholdRatio: (freezeThreshold / 100.0).clamp(0.2, 0.7),
                activeColor: AppColors.forTrustScore(val),
                trackColor: trackColor,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: clamped, end: clamped),
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: val.round().toString(),
                          style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.8,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.deepNavy,
                          ),
                        ),
                        TextSpan(
                          text: ' / 100',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Trust Score • Freeze < ${freezeThreshold.round()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SemiGaugePainter extends CustomPainter {
  const _SemiGaugePainter({
    required this.progress,
    required this.thresholdRatio,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double thresholdRatio;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 18.0;
    final radius = (size.width - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height - 6);
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final glowPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: math.pi,
        endAngle: math.pi * 2,
        colors: [
          activeColor.withValues(alpha: 0.8),
          activeColor,
        ],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, math.pi, math.pi, false, trackPaint);
    final sweep = math.pi * progress.clamp(0.02, 1.0);
    canvas.drawArc(rect, math.pi, sweep, false, glowPaint);
    canvas.drawArc(rect, math.pi, sweep, false, activePaint);

    // Custom Freeze Trigger Score threshold tick marker
    final angle = math.pi + math.pi * thresholdRatio;
    final inner = Offset(
      center.dx + (radius - strokeWidth * 0.68) * math.cos(angle),
      center.dy + (radius - strokeWidth * 0.68) * math.sin(angle),
    );
    final outer = Offset(
      center.dx + (radius + strokeWidth * 0.68) * math.cos(angle),
      center.dy + (radius + strokeWidth * 0.68) * math.sin(angle),
    );
    final tickPaint = Paint()
      ..color = AppColors.criticalRed
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(inner, outer, tickPaint);
  }

  @override
  bool shouldRepaint(covariant _SemiGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.thresholdRatio != thresholdRatio ||
      oldDelegate.activeColor != activeColor;
}
