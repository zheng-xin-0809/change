import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
        border: Border.all(color: foreground.withValues(alpha: 0.14), width: 1),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, deeper],
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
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
    this.semanticsLabel,
    this.animatedNumberValue,
    this.animatedNumberFormat,
  });

  final double loggedCalories;
  final double targetCalories;
  final String centerTitle;
  final String centerSubtitle;
  final double size;
  final String? semanticsLabel;
  final double? animatedNumberValue;
  final String Function(double)? animatedNumberFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final accent = readableAccent(theme.colorScheme.primary, palette.card);
    final isOverTarget =
        targetCalories > 0 && loggedCalories > targetCalories * 1.05;
    final activeColor = isOverTarget ? palette.carbs : accent;
    final progress = targetCalories <= 0
        ? 0.0
        : (loggedCalories / targetCalories).clamp(0.0, 1.0);
    final duration = motionDuration(context, const Duration(milliseconds: 420));
    final titleStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      label: semanticsLabel ?? '$centerTitle $centerSubtitle',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: progress),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            painter: _RingPainter(
              progress: value,
              color: activeColor,
              trackColor: activeColor.withValues(alpha: 0.14),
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
                      child:
                          animatedNumberValue != null &&
                              animatedNumberFormat != null
                          ? AnimatedMetricText(
                              value: animatedNumberValue!,
                              format: animatedNumberFormat!,
                              style: titleStyle,
                            )
                          : Text(centerTitle, style: titleStyle),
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
    final highlight = Color.lerp(color, Colors.white, 0.22)!;
    final sweep = SweepGradient(
      startAngle: 0,
      endAngle: math.pi * 2,
      colors: [color, highlight, color],
      stops: const [0.0, 0.45, 1.0],
      transform: const GradientRotation(-math.pi / 2),
    );
    final arcPaint = Paint()
      ..shader = sweep.createShader(rect)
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
    final palette = AppSurfacePalette.of(context);
    final ratio = target <= 0 ? 0.0 : (logged / target).clamp(0.0, 1.0);
    final reached = target > 0 && logged >= target * 0.95;
    final duration = motionDuration(context, const Duration(milliseconds: 360));

    return Semantics(
      label: '$label $valueText',
      excludeSemantics: true,
      child: Padding(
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
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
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
                decoration: BoxDecoration(
                  color: trackColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: palette.border.withValues(alpha: 0.35),
                    width: 0.5,
                  ),
                ),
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
    final palette = AppSurfacePalette.of(context);
    final cKcal = targets.carbsG * 4;
    final pKcal = targets.proteinG * 4;
    final fKcal = targets.fatG * 9;
    final total = cKcal + pKcal + fKcal;
    if (total <= 0) {
      return ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(height: height, color: palette.border),
        ),
      );
    }
    final cFlex = math.max(1, ((cKcal / total) * 1000).round());
    final pFlex = math.max(1, ((pKcal / total) * 1000).round());
    final fFlex = math.max(1, ((fKcal / total) * 1000).round());
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              Expanded(
                flex: cFlex,
                child: Container(color: palette.carbs),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: pFlex,
                child: Container(color: palette.protein),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: fFlex,
                child: Container(color: palette.fat),
              ),
            ],
          ),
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
    this.rangeLabel,
    this.averageLabel,
  });

  final List<WeightEntry> entries;
  final double height;
  final String? rangeLabel;
  final String? averageLabel;

  @override
  Widget build(BuildContext context) {
    if (entries.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final accent = readableAccent(theme.colorScheme.primary, palette.card);
    final duration = motionDuration(context, const Duration(milliseconds: 450));
    final values = entries.map((e) => e.kilograms).toList();
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final displayRange =
        rangeLabel ??
        '${minVal.toStringAsFixed(1)}–${maxVal.toStringAsFixed(1)} kg';
    final semanticsParts = [
      if (rangeLabel != null && rangeLabel!.isNotEmpty) rangeLabel!,
      if (averageLabel != null && averageLabel!.isNotEmpty) averageLabel!,
    ];

    return Semantics(
      label: semanticsParts.join(', '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (averageLabel != null && averageLabel!.isNotEmpty) ...[
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                averageLabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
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
                  haloColor: palette.card,
                  gridColor: palette.border,
                  progress: progress,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                entries.first.date.substring(5),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayRange,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                entries.last.date.substring(5),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.values,
    required this.color,
    required this.haloColor,
    required this.gridColor,
    required this.progress,
  });

  final List<double> values;
  final Color color;
  final Color haloColor;
  final Color gridColor;
  final double progress;

  void _drawDashedLine(
    Canvas canvas,
    double startX,
    double endX,
    double y,
    Paint paint,
  ) {
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    var x = startX;
    while (x < endX) {
      final nextX = math.min(x + dashWidth, endX);
      canvas.drawLine(Offset(x, y), Offset(nextX, y), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs();
    const padX = 10.0;
    const padY = 10.0;
    final usableW = size.width - padX * 2;
    final usableH = size.height - padY * 2;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    _drawDashedLine(canvas, padX, size.width - padX, padY, gridPaint);
    _drawDashedLine(
      canvas,
      padX,
      size.width - padX,
      size.height - padY,
      gridPaint,
    );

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

    final glowPaint = Paint()..color = color.withValues(alpha: 0.18);
    final dotPaint = Paint()..color = color;
    final haloPaint = Paint()..color = haloColor;
    for (var i = 0; i < points.length; i++) {
      final isLast = i == points.length - 1;
      if (isLast) {
        canvas.drawCircle(points[i], 8.5, glowPaint);
      }
      canvas.drawCircle(points[i], isLast ? 5.4 : 3.2, haloPaint);
      canvas.drawCircle(points[i], isLast ? 3.8 : 2.1, dotPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.haloColor != haloColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.values != values;
}

/// Data point for a single day in [WeeklyCaloriesChart].
class WeeklyBarDatum {
  const WeeklyBarDatum({
    required this.date,
    required this.shortLabel,
    required this.loggedCalories,
    required this.targetCalories,
    required this.isTraining,
    required this.checkedIn,
  });

  final String date;
  final String shortLabel;
  final double loggedCalories;
  final double targetCalories;
  final bool isTraining;
  final bool checkedIn;
}

/// Interactive 7-day vertical calorie bar chart with target reference line.
class WeeklyCaloriesChart extends StatelessWidget {
  const WeeklyCaloriesChart({
    super.key,
    required this.data,
    required this.selectedIndex,
    required this.onSelect,
    this.height = 148,
  });

  final List<WeeklyBarDatum> data;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final accent = readableAccent(theme.colorScheme.primary, palette.card);
    final duration = motionDuration(context, const Duration(milliseconds: 380));
    final plotHeight = math.max(64.0, height - 44.0);

    final targetDays = data.where((d) => d.targetCalories > 0).toList();
    final avgTarget = targetDays.isEmpty
        ? 0.0
        : targetDays.fold<double>(0.0, (sum, d) => sum + d.targetCalories) /
              targetDays.length;
    final maxLogged = data.fold<double>(
      0.0,
      (best, d) => math.max(best, d.loggedCalories),
    );
    final maxTarget = data.fold<double>(
      0.0,
      (best, d) => math.max(best, d.targetCalories),
    );
    final ceiling = math.max(maxLogged, math.max(avgTarget, maxTarget));
    final maxScale = ceiling <= 0 ? 1.0 : ceiling * 1.1;
    final targetRatio = avgTarget > 0
        ? (avgTarget / maxScale).clamp(0.0, 1.0)
        : null;

    Color barColorFor(WeeklyBarDatum item, bool isSelected) {
      if (item.loggedCalories <= 0) {
        return isSelected ? accent.withValues(alpha: 0.35) : palette.border;
      }
      final Color base;
      if (item.targetCalories > 0 &&
          item.loggedCalories > item.targetCalories * 1.05) {
        base = palette.carbs;
      } else if (item.targetCalories > 0 &&
          item.loggedCalories >= item.targetCalories * 0.85) {
        base = palette.protein;
      } else {
        base = accent;
      }
      return isSelected ? base : base.withValues(alpha: 0.62);
    }

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          if (targetRatio != null)
            Positioned(
              left: 0,
              right: 0,
              top: 4,
              height: plotHeight,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _TargetLinePainter(
                    ratio: targetRatio,
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.35,
                    ),
                  ),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < data.length; index++)
                Expanded(
                  child: _WeeklyBarColumn(
                    index: index,
                    item: data[index],
                    isSelected: index == selectedIndex,
                    plotHeight: plotHeight,
                    maxScale: maxScale,
                    duration: duration,
                    barColor: barColorFor(data[index], index == selectedIndex),
                    accent: accent,
                    palette: palette,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelect(index);
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeeklyBarColumn extends StatelessWidget {
  const _WeeklyBarColumn({
    required this.index,
    required this.item,
    required this.isSelected,
    required this.plotHeight,
    required this.maxScale,
    required this.duration,
    required this.barColor,
    required this.accent,
    required this.palette,
    required this.onTap,
  });

  final int index;
  final WeeklyBarDatum item;
  final bool isSelected;
  final double plotHeight;
  final double maxScale;
  final Duration duration;
  final Color barColor;
  final Color accent;
  final AppSurfacePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasCalories = item.loggedCalories > 0;
    final norm = hasCalories
        ? (item.loggedCalories / maxScale).clamp(0.0, 1.0)
        : 0.0;
    final targetBarHeight = hasCalories
        ? math.max(8.0, norm * plotHeight)
        : 6.0;
    final dotColor = isSelected
        ? accent
        : (item.isTraining ? palette.protein : palette.rest);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${item.shortLabel}, ${item.loggedCalories.round()} kcal',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('weekly_bar_$index'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: plotHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: hasCalories ? 0.0 : 6.0,
                      end: targetBarHeight,
                    ),
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedHeight, _) => Container(
                      width: 20,
                      height: animatedHeight.clamp(0.0, plotHeight),
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(7),
                        border: isSelected && hasCalories
                            ? Border.all(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.14,
                                ),
                                width: 1,
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected ? palette.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isSelected ? accent : Colors.transparent,
                    width: 1.2,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.shortLabel,
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isSelected
                          ? accent
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 5,
                child: item.checkedIn
                    ? Center(
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetLinePainter extends CustomPainter {
  const _TargetLinePainter({required this.ratio, required this.color});

  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = (size.height * (1.0 - ratio.clamp(0.0, 1.0)))
        .clamp(1.0, math.max(1.0, size.height - 1.0))
        .toDouble();
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    var x = 4.0;
    final endX = size.width - 4.0;
    while (x < endX) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dashWidth, endX), y),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(_TargetLinePainter oldDelegate) =>
      oldDelegate.ratio != ratio || oldDelegate.color != color;
}
