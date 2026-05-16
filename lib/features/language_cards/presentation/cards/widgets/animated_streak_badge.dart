import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Badge that shows the streak with three layers of feedback:
///   1. A short pulse + color flash whenever the value increases.
///   2. A persistent scale that *grows progressively* with every right
///      answer up to streak 10 (1.0 → ~1.5).
///   3. Once the streak passes 10 the container starts a continuous
///      side-to-side shake — visual urgency for streaks "on fire".
class AnimatedStreakBadge extends StatefulWidget {
  const AnimatedStreakBadge({super.key, required this.streak});

  final int streak;

  @override
  State<AnimatedStreakBadge> createState() => _AnimatedStreakBadgeState();
}

class _AnimatedStreakBadgeState extends State<AnimatedStreakBadge>
    with TickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 450);
  static const int _shakeThreshold = 10;
  // At streak [_shakeThreshold] the badge is at its largest base scale.
  static const double _baseScaleAtMax = 1.5;
  // Shake parameters.
  static const Duration _shakePeriod = Duration(milliseconds: 240);
  static const double _shakeAmplitudePx = 3;
  static const double _shakeRotationRad = 0.03;

  late final AnimationController _pulseCtrl;
  late final AnimationController _shakeCtrl;
  late final Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(duration: _pulseDuration, vsync: this);
    _shakeCtrl = AnimationController(duration: _shakePeriod, vsync: this);
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.25)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 60,
      ),
    ]).animate(_pulseCtrl);
    _maybeStartShake();
  }

  @override
  void didUpdateWidget(AnimatedStreakBadge old) {
    super.didUpdateWidget(old);
    if (widget.streak > old.streak) {
      _pulseCtrl.forward(from: 0);
    }
    _maybeStartShake();
  }

  void _maybeStartShake() {
    final shouldShake = widget.streak > _shakeThreshold;
    if (shouldShake && !_shakeCtrl.isAnimating) {
      _shakeCtrl.repeat();
    } else if (!shouldShake && _shakeCtrl.isAnimating) {
      _shakeCtrl
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  // 1.0 at streak 0, [_baseScaleAtMax] at streak >= _shakeThreshold.
  double get _baseScale {
    final t =
        (widget.streak / _shakeThreshold).clamp(0.0, 1.0).toDouble();
    return 1.0 + (_baseScaleAtMax - 1.0) * t;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The row's *structure* is constant across animation frames — its
    // identity is preserved as `child` of AnimatedBuilder, so nested
    // TweenAnimationBuilders (the count-up) are NOT rebuilt every
    // tick and animate cleanly.
    final staticRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.local_fire_department,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: 8),
        const Text('Стрик: '),
        _AnimatedStreakNumber(streak: widget.streak),
      ],
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseCtrl, _shakeCtrl]),
      builder: (context, child) {
        final shakePhase = _shakeCtrl.value * 2 * math.pi;
        final shakeDx = _shakeCtrl.isAnimating
            ? math.sin(shakePhase) * _shakeAmplitudePx
            : 0.0;
        final shakeRotation = _shakeCtrl.isAnimating
            ? math.sin(shakePhase) * _shakeRotationRad
            : 0.0;
        return Transform.translate(
          offset: Offset(shakeDx, 0),
          child: Transform.rotate(
            angle: shakeRotation,
            child: Transform.scale(
              scale: _baseScale * _pulseScale.value,
              child: child,
            ),
          ),
        );
      },
      child: staticRow,
    );
  }
}

/// Isolated count-up text so the TweenAnimationBuilder lives at a
/// stable position in the tree (parent AnimatedBuilder reuses it via
/// `child:`) and only re-runs its tween when [streak] actually changes.
class _AnimatedStreakNumber extends StatelessWidget {
  const _AnimatedStreakNumber({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<int>(
      duration: const Duration(milliseconds: 250),
      tween: IntTween(begin: 0, end: streak),
      builder: (context, value, _) => Text(
        '$value',
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
