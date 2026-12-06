import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/format.dart';
import '../../../domain/plan.dart';
import '../../../theme.dart';
import 'activity_style.dart';

/// Share of the activity still left, 0..1.
double ringProgress(int secondsRemaining, int duration) {
  final total = duration == 0 ? 1 : duration;
  return math.max(0, math.min(1, secondsRemaining / total));
}

String ringStatus(bool isCompleted, ActivityType? type) {
  if (isCompleted) return 'DONE';
  return switch (type) {
    ActivityType.rest => 'REST',
    ActivityType.learning => 'LEARNING',
    _ => 'WORK',
  };
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.type,
    required this.isCompleted,
    required this.secondsRemaining,
    required this.duration,
    required this.stepIndex,
    required this.totalSteps,
  });

  final ActivityType? type;
  final bool isCompleted;
  final int secondsRemaining;
  final int duration;
  final int stepIndex;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final apex = context.apexColors;
    final color = isCompleted ? apex.success : activityColor(context, type);
    final timeText = isCompleted ? '00:00' : formatTime(secondsRemaining);
    final remaining = isCompleted
        ? 0.0
        : ringProgress(secondsRemaining, duration);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 288, maxHeight: 288),
      child: AspectRatio(
        aspectRatio: 1,
        child: Semantics(
          container: true,
          label:
              '${ringStatus(isCompleted, type)}, $timeText, '
              'step ${stepIndex + 1} of $totalSteps',
          excludeSemantics: true,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: remaining),
                  duration: const Duration(seconds: 1),
                  curve: Curves.linear,
                  builder: (context, value, _) => CustomPaint(
                    painter: _RingPainter(
                      progress: value,
                      color: color,
                      track: scheme.onSurface.withValues(alpha: 0.1),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(36),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ringStatus(isCompleted, type),
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        timeText,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 60,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.5,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: apex.chip.withValues(alpha: 0.4),
                          border: Border.all(color: apex.line),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          child: Text(
                            'Step ${stepIndex + 1} of $totalSteps',
                            style: TextStyle(
                              color: apex.inkSoft,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabularFigures,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  // Geometry of the 240 unit design: radius 100, stroke 10.
  static const _viewBox = 240.0;
  static const _radius = 100.0;
  static const _stroke = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / _viewBox;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = _radius * scale;
    final stroke = _stroke * scale;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * scale),
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
