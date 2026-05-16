import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../di/session_providers.dart';
import '../../domain/entities/answer.dart';
import 'widgets/animated_streak_badge.dart';
import 'widgets/bottom_fire_strip.dart';
import 'widgets/card_stack.dart';
import 'widgets/empty_state.dart';

// Creative haptic differentiation (research R3):
// - Right answer: a single light tap — clean, satisfying click.
// - Wrong answer: 6 heavy impacts spaced 150 ms apart (~900 ms of
//   rumble). iOS / Flutter give us no continuous-haptic primitive
//   at this layer, so we emulate one with a short repeating burst.
const Duration _wrongHapticInterval = Duration(milliseconds: 150);
const int _wrongHapticBursts = 6;

// `keepFiring()` is checked between bursts so callers can short-circuit
// the chain (e.g. on dispose / navigation away) and stop firing haptics
// for a screen the user has already left.
Future<void> _hapticWrong({required bool Function() keepFiring}) async {
  for (var i = 0; i < _wrongHapticBursts; i++) {
    if (!keepFiring()) return;
    unawaited(HapticFeedback.heavyImpact());
    await Future<void>.delayed(_wrongHapticInterval);
  }
}

// Error-shake parameters (standard "no" gesture).
const Duration _errorShakeDuration = Duration(milliseconds: 480);
const double _errorShakeAmplitudePx = 18;
const int _errorShakeOscillations = 4;

// Background flash parameters.
const Duration _flashDuration = Duration(milliseconds: 600);
const double _flashPeakAlpha = 0.35;

class CardsPage extends ConsumerStatefulWidget {
  const CardsPage({super.key});

  @override
  ConsumerState<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends ConsumerState<CardsPage>
    with TickerProviderStateMixin {
  late final AnimationController _shakeCtrl;
  late final AnimationController _flashCtrl;
  Color _flashColor = Colors.transparent;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      duration: _errorShakeDuration,
      vsync: this,
    );
    _flashCtrl = AnimationController(
      duration: _flashDuration,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _flashCtrl.dispose();
    super.dispose();
  }

  void _flash(Color color) {
    // setState so the new colour is observed by Flutter's reactivity
    // model and not relied upon as a side-effect of the AnimatedBuilder
    // tick happening to read the mutated field.
    setState(() {
      _flashColor = color;
    });
    _flashCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    // Side effect: haptic + shake + screen flash on every committed answer.
    // Invariant: `Session.answer` is the only path that appends to
    // `history`; `restart` preserves it. So a strict length increase
    // here is exactly one new commit. If future code adds undo/replay,
    // promote this to a dedicated event provider.
    ref.listen(sessionProvider, (prev, next) {
      if (prev == null) return;
      if (next.history.length != prev.history.length + 1) return;
      final last = next.history.last;
      if (last == Answer.right) {
        unawaited(HapticFeedback.lightImpact());
        _flash(Colors.green);
      } else {
        unawaited(_hapticWrong(keepFiring: () => mounted));
        _shakeCtrl.forward(from: 0);
        _flash(Colors.red);
      }
    });

    final session = ref.watch(sessionProvider);
    final notifier = ref.read(sessionProvider.notifier);
    final showPreview = session.history.isEmpty && !session.isExhausted;

    return Scaffold(
      appBar: AppBar(
        title: AnimatedStreakBadge(streak: session.currentStreak),
        centerTitle: true,
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([_shakeCtrl, _flashCtrl]),
        builder: (context, child) {
          // Damped sine: amplitude decays from 1 to 0 over the duration.
          final t = _shakeCtrl.value;
          final dx = math.sin(t * math.pi * _errorShakeOscillations) *
              _errorShakeAmplitudePx *
              (1 - t);
          // Flash: rises fast (0..0.3), decays slowly (0.3..1.0).
          final f = _flashCtrl.value;
          final flashAlpha = (f < 0.3
                  ? f / 0.3
                  : 1.0 - (f - 0.3) / 0.7) *
              _flashPeakAlpha;
          return Stack(
            children: [
              Transform.translate(
                offset: Offset(dx, 0),
                child: child,
              ),
              // Always in the tree — alpha drives visibility. Keeping the
              // ColoredBox mounted avoids a first-frame insertion gap
              // that made the very first flash imperceptible.
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: _flashColor.withValues(alpha: flashAlpha),
                  ),
                ),
              ),
            ],
          );
        },
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: session.isExhausted
                          ? EmptyState(
                              key: const ValueKey('empty'),
                              onRestart: notifier.restart,
                            )
                          : CardStack(
                              key: const ValueKey('cards'),
                              topCard: session.deck.first,
                              peekCard: session.deck.length >= 2
                                  ? session.deck[1]
                                  : null,
                              showPreview: showPreview,
                              onCommit: (d) =>
                                  notifier.answer(direction: d),
                            ),
                    ),
                  ),
                ),
              ),
              const BottomFireStrip(),
            ],
          ),
        ),
      ),
    );
  }
}
