import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Respects system reduce-motion settings across all custom animations.
Duration motionDuration(BuildContext context, Duration normal) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

/// Finite entrance fade + gentle upward glide that settles cleanly in tests.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.order = 0,
    this.offsetY = 12,
  });

  final Widget child;
  final int order;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    final ms = (220 + (order.clamp(0, 5) * 40));
    final duration = motionDuration(context, Duration(milliseconds: ms));
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, content) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * offsetY),
          child: content,
        ),
      ),
      child: child,
    );
  }
}

/// Subtle tactile press-scale micro-interaction with optional haptic feedback.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final bool haptic;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, const Duration(milliseconds: 120));
    return AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: widget.borderRadius,
        child: InkWell(
          borderRadius: widget.borderRadius,
          onHighlightChanged: widget.onTap == null ? null : _setPressed,
          onTap: widget.onTap == null
              ? null
              : () {
                  if (widget.haptic) HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Smoothly animates a numeric metric when switching slots or logging meals.
class AnimatedMetricText extends StatelessWidget {
  const AnimatedMetricText({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 280),
  });

  final double value;
  final String Function(double animated) format;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final effective = motionDuration(context, duration);
    final tabularStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (effective == Duration.zero) {
      return Text(format(value), style: tabularStyle);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: effective,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) =>
          Text(format(animated), style: tabularStyle),
    );
  }
}

/// Crossfade + subtle vertical slide between top-level navigation pages.
class SmoothTabSwitcher extends StatelessWidget {
  const SmoothTabSwitcher({
    super.key,
    required this.tabIndex,
    required this.child,
  });

  final int tabIndex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, const Duration(milliseconds: 220));
    if (duration == Duration.zero) return child;
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (content, animation) {
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offset, child: content),
        );
      },
      child: KeyedSubtree(key: ValueKey('tab_page_$tabIndex'), child: child),
    );
  }
}
