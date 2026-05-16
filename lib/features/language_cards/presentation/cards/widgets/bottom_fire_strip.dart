import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/session_providers.dart';
import 'fire_icon.dart';

/// Full-width strip just above the bottom navigation bar that ignites
/// once the streak crosses the celebration threshold. The flame is
/// only *mounted* once intensity becomes positive, so the GLSL shader
/// burns zero GPU cycles below the threshold.
class BottomFireStrip extends ConsumerWidget {
  const BottomFireStrip({super.key});

  // Below this streak the strip is invisible. By [_fullStreak] it has
  // reached full opacity. Linear interpolation in between.
  static const int _igniteStreak = 10;
  static const int _fullStreak = 15;
  // Strip height = 20 % of the viewport, clamped to a sensible range.
  static const double _heightFraction = 0.20;
  static const double _heightMin = 80;
  static const double _heightMax = 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(
      sessionProvider.select((s) => s.currentStreak),
    );
    final t = ((streak - _igniteStreak) / (_fullStreak - _igniteStreak))
        .clamp(0.0, 1.0);
    final stripHeight = (MediaQuery.sizeOf(context).height * _heightFraction)
        .clamp(_heightMin, _heightMax);
    // Always reserve the layout space so the cards area doesn't jump
    // when the flame ignites, but only mount the shader when t > 0.
    return IgnorePointer(
      child: SizedBox(
        height: stripHeight,
        width: double.infinity,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: t > 0
              ? KeyedSubtree(
                  key: const ValueKey('fire-on'),
                  child: FireIcon(size: double.infinity, intensity: t),
                )
              : const SizedBox.shrink(key: ValueKey('fire-off')),
        ),
      ),
    );
  }
}
