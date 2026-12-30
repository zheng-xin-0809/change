import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Respects system reduce-motion settings across all custom animations.
Duration motionDuration(BuildContext context, Duration normal) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

/// Finite entrance fade + gentle upward glide using a single bounded 360ms
/// stagger interval so cascading cards always settle cleanly in tests.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.order = 0,
    this.offsetY = 10,
  });

  final Widget child;
  final int order;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, const Duration(milliseconds: 360));
    if (duration == Duration.zero) return child;
    final begin = order.clamp(0, 5) * 0.08;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Interval(begin, 1.0, curve: Curves.easeOutCubic),
      builder: (context, value, content) => Opacity(
        opacity: value.clamp(0.0, 1.0),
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

/// Crossfade + directional horizontal slide between top-level navigation pages.
class SmoothTabSwitcher extends StatelessWidget {
  const SmoothTabSwitcher({
    super.key,
    required this.tabIndex,
    required this.child,
    this.previousIndex = 0,
  });

  final int tabIndex;
  final int previousIndex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, const Duration(milliseconds: 220));
    if (duration == Duration.zero) return child;
    final forward = tabIndex >= previousIndex;
    final dx = forward ? 0.03 : -0.03;
    final incomingKey = ValueKey('tab_page_$tabIndex');

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutQuart,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (content, animation) {
        final isIncoming = content.key == incomingKey;
        final offset = Tween<Offset>(
          begin: Offset(isIncoming ? dx : -dx, 0),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offset, child: content),
        );
      },
      child: KeyedSubtree(key: incomingKey, child: child),
    );
  }
}

/// Finite one-shot spring pop for celebratory badges, streaks, and status pills.
class SpringPop extends StatelessWidget {
  const SpringPop({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 260),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final effective = motionDuration(context, duration);
    if (effective == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1.0),
      duration: effective,
      curve: Curves.easeOutBack,
      builder: (context, scale, content) =>
          Transform.scale(scale: scale, child: content),
      child: child,
    );
  }
}

/// Safely displays a non-stacking feedback snack bar.
void showFeedbackSnackBar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}
