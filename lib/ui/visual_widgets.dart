import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../services/calculation_service.dart';
import 'app_theme.dart';
import 'motion.dart';

/// Soft gradient hero surface tinted by the user's chosen accent color,
/// always preserving WCAG >= 4.5:1 foreground contrast.
class HeroAccentCard extends StatelessWidget {
  const HeroAccentCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final foreground = textOnAccent(primary);
    final deeper = Color.lerp(
      primary,
      foreground == Colors.white ? Colors.black : Colors.white,
      0.16,
    )!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, deeper],
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme(
          data: IconThemeData(color: foreground),
          child: Padding(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    );
  }
}

/// Compact pill badge for streaks, counts, and status tags.
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: foregroundColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// Animated Apple-Fitness-style ring gauge for calorie progress.
class CalorieRingGauge extends StatelessWidget {
  const CalorieRingGauge({
    super.key,
    required this.loggedCalories,
    required this.targetCalories,
    required this.centerTitle,
    required this.centerSubtitle,
    this.size = 112,
  });

  final double loggedCalories;
  final double targetCalories;
  final String centerTitle;
  final String centerSubtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = readableAccent(theme.colorScheme.primary, Colors.white);
    final progress = targetCalories <= 0
        ? 0.0
        : (loggedCalories / targetCalories).clamp(0.0, 1.0);
    final duration = motionDuration(context, const Duration(milliseconds: 420));

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: progress),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          painter: _RingPainter(
            progress: value,
            color: accent,
            trackColor: accent.withValues(alpha: 0.14),
            strokeWidth: 10,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      centerTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      centerSubtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

/// Animated color-coded progress bar for Carbs, Protein, or Fat.
class AnimatedMacroBar extends StatelessWidget {
  const AnimatedMacroBar({
    super.key,
    required this.label,
    required this.valueText,
    required this.logged,
    required this.target,
    required this.color,
    required this.trackColor,
  });

  final String label;
  final String valueText;
  final double logged;
  final double target;
  final Color color;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = target <= 0 ? 0.0 : (logged / target).clamp(0.0, 1.0);
    final reached = target > 0 && logged >= target * 0.95;
    final duration = motionDuration(context, const Duration(milliseconds: 360));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              Text(label, style: theme.textTheme.titleSmall),
              Text(
                valueText,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (reached) Icon(Icons.check_circle, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 9,
              color: trackColor,
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: ratio),
                duration: duration,
                curve: Curves.easeOutCubic,
                builder: (context, animated, _) => FractionallySizedBox(
                  widthFactor: animated,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Proportional horizontal stacked pill bar showing C / P / F caloric mix.
class MacroSplitBar extends StatelessWidget {
  const MacroSplitBar({super.key, required this.targets, this.height = 8});

  final MacroTargets targets;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cKcal = targets.carbsG * 4;
    final pKcal = targets.proteinG * 4;
    final fKcal = targets.fatG * 9;
    final total = cKcal + pKcal + fKcal;
    if (total <= 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(height: height, color: MacroPalette.cardBorder),
      );
    }
    final cFlex = math.max(1, ((cKcal / total) * 1000).round());
    final pFlex = math.max(1, ((pKcal / total) * 1000).round());
    final fFlex = math.max(1, ((fKcal / total) * 1000).round());
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              flex: cFlex,
              child: Container(color: MacroPalette.carbs),
            ),
            const SizedBox(width: 2),
            Expanded(
              flex: pFlex,
              child: Container(color: MacroPalette.protein),
            ),
            const SizedBox(width: 2),
            Expanded(
              flex: fFlex,
              child: Container(color: MacroPalette.fat),
            ),
          ],
        ),
      ),
    );
  }
}

/// Animated smooth-curve sparkline for recent body weight entries.
class WeightTrendSparkline extends StatelessWidget {
  const WeightTrendSparkline({
    super.key,
    required this.entries,
    this.height = 72,
  });

  final List<WeightEntry> entries;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (entries.length < 2) return const SizedBox.shrink();
    final accent = readableAccent(
      Theme.of(context).colorScheme.primary,
      Colors.white,
    );
    final duration = motionDuration(context, const Duration(milliseconds: 450));
    final values = entries.map((e) => e.kilograms).toList();
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) => CustomPaint(
              painter: _SparklinePainter(
                values: values,
                color: accent,
                progress: progress,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              entries.first.date.substring(5),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              '${minVal.toStringAsFixed(1)}–${maxVal.toStringAsFixed(1)} kg',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              entries.last.date.substring(5),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.values,
    required this.color,
    required this.progress,
  });

  final List<double> values;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs();
    const padX = 8.0;
    const padY = 10.0;
    final usableW = size.width - padX * 2;
    final usableH = size.height - padY * 2;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final t = i / (values.length - 1);
      final norm = span < 0.01 ? 0.5 : (values[i] - minVal) / span;
      final x = padX + t * usableW;
      final y = padY + (1 - norm) * usableH;
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height),
    );

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = color;
    final haloPaint = Paint()..color = Colors.white;
    for (var i = 0; i < points.length; i++) {
      final isLast = i == points.length - 1;
      canvas.drawCircle(points[i], isLast ? 5.5 : 3.2, haloPaint);
      canvas.drawCircle(points[i], isLast ? 3.8 : 2.1, dotPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.values != values;
}
