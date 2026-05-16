import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/entities/card.dart' as domain;
import '../../../domain/entities/swipe_direction.dart';
import 'card_body.dart';

/// Interactive swipeable card: gesture + snap-back + exit, plus US3
/// polish (rotation while dragging, color tint overlay, first-card
/// animated preview). The card produces a single horizontal offset
/// (`_dx`) that drives translation, rotation, AND tint — so the same
/// formulas work for user drag, snap-back, exit, and preview alike.
class SwipeableCard extends StatefulWidget {
  const SwipeableCard({
    super.key,
    required this.card,
    required this.onCommit,
    this.onCommitStart,
    this.showPreview = false,
  });

  final domain.Card card;

  /// Fired when the exit animation **completes** — parent should advance
  /// the deck here.
  final void Function(SwipeDirection direction) onCommit;

  /// Fired at the **start** of the exit animation, so the parent can
  /// run a lock-step incoming animation on the peek card (T042).
  final void Function(SwipeDirection direction)? onCommitStart;

  /// When true, on first mount the card auto-demonstrates a swipe
  /// (right-then-left) so the user knows the interaction is swipe.
  /// Research R14 / T051. The preview is cancellable by touch.
  final bool showPreview;

  @override
  State<SwipeableCard> createState() => _SwipeableCardState();
}

enum _Mode { idle, snapping, exiting, previewing }

class _SwipeableCardState extends State<SwipeableCard>
    with SingleTickerProviderStateMixin {
  // Commit thresholds.
  static const double _commitDistanceFactor = 0.25;
  static const double _commitVelocityPxPerS = 800.0;

  // Animation durations.
  static const Duration _snapBackDuration = Duration(milliseconds: 300);
  static const Duration _exitDuration = Duration(milliseconds: 250);
  static const double _exitTravelFactor = 1.5;
  static const Duration _previewDuration = Duration(milliseconds: 1600);
  static const Duration _previewCancelDuration = Duration(milliseconds: 100);
  static const double _previewPeakFactor = 0.20;

  // US3 visual factors.
  static const double _maxDragRotationFactor = 0.25; // radians per (dx/width)
  static const double _maxTintOpacity = 0.4;

  late final AnimationController _animCtrl;

  double _dx = 0;
  double _startDx = 0;
  double _endDx = 0;
  Curve _curve = Curves.linear;
  _Mode _mode = _Mode.idle;
  SwipeDirection? _pendingCommitDirection;

  @override
  void initState() {
    super.initState();
    // Eager initialization (not `late final = ...`) so dispose() never
    // triggers a lazy Ticker creation on a deactivated element.
    _animCtrl = AnimationController(vsync: this)..addListener(_onAnim);
    if (widget.showPreview) {
      // Defer to post-frame so LayoutBuilder has measured — preview
      // offsets depend on card width. (Per Flutter Rules: post-frame is
      // reserved for genuine layout/frame timing — that's this case.)
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.showPreview) return;
        _runPreview();
      });
    }
  }

  // Note: card-change reset lives in the parent's `ValueKey(topCard)` —
  // a new key recreates this State, so there's nothing to do in
  // didUpdateWidget. Keep the reset path here removed so both
  // mechanisms don't drift.

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _onAnim() {
    if (!mounted) return;
    setState(() {});
    if (!_animCtrl.isCompleted) return;

    switch (_mode) {
      case _Mode.exiting:
        final pending = _pendingCommitDirection;
        final onCommit = widget.onCommit;
        _mode = _Mode.idle;
        _pendingCommitDirection = null;
        if (pending != null) {
          // Defer to the next frame so the chain
          //   ticker tick → onCommit → notifier.answer → ref.listen
          //   → other controllers' forward()
          // doesn't run inside an animation callback. Synchronous
          // side-effects from listeners are exactly the pattern that
          // tends to break on framework upgrades.
          SchedulerBinding.instance.addPostFrameCallback((_) {
            onCommit(pending);
          });
        }
      case _Mode.snapping:
      case _Mode.previewing:
        setState(() {
          _mode = _Mode.idle;
          _dx = 0;
          _startDx = 0;
          _endDx = 0;
          _animCtrl.value = 0;
        });
      case _Mode.idle:
        break;
    }
  }

  void _onPointerDown(PointerDownEvent _) {
    if (_mode != _Mode.previewing) return;
    // User touched the card during preview — cancel and snap to rest.
    _animCtrl.stop();
    _startDx = _dx;
    _endDx = 0;
    _curve = Curves.easeOut;
    _mode = _Mode.snapping;
    _animCtrl
      ..duration = _previewCancelDuration
      ..forward(from: 0);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_mode != _Mode.idle) return;
    setState(() => _dx += details.delta.dx);
  }

  void _onPanEnd(DragEndDetails details, double cardWidth) {
    if (_mode != _Mode.idle) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final distance = _dx.abs();
    final commit = distance > cardWidth * _commitDistanceFactor ||
        velocity.abs() > _commitVelocityPxPerS;
    if (commit) {
      _runExit(cardWidth);
    } else {
      _runSnapBack();
    }
  }

  void _runSnapBack() {
    _startDx = _dx;
    _endDx = 0;
    _curve = Curves.easeOutBack;
    _mode = _Mode.snapping;
    _animCtrl
      ..duration = _snapBackDuration
      ..forward(from: 0);
  }

  void _runExit(double cardWidth) {
    _startDx = _dx;
    final direction =
        _dx >= 0 ? SwipeDirection.right : SwipeDirection.left;
    _endDx =
        (direction == SwipeDirection.right ? 1 : -1) *
            cardWidth *
            _exitTravelFactor;
    _curve = Curves.easeIn;
    _pendingCommitDirection = direction;
    _mode = _Mode.exiting;
    widget.onCommitStart?.call(direction);
    _animCtrl
      ..duration = _exitDuration
      ..forward(from: 0);
  }

  void _runPreview() {
    _mode = _Mode.previewing;
    _animCtrl
      ..duration = _previewDuration
      ..forward(from: 0);
  }

  double _effectiveDx(double cardWidth) {
    switch (_mode) {
      case _Mode.idle:
        return _dx;
      case _Mode.snapping:
      case _Mode.exiting:
        return lerpDouble(
              _startDx,
              _endDx,
              _curve.transform(_animCtrl.value),
            ) ??
            _endDx;
      case _Mode.previewing:
        return _previewOffset(cardWidth, _animCtrl.value);
    }
  }

  /// Piecewise-linear time scrub over the preview sequence:
  /// 400 ms wait at 0 → 350 ms slide right → 250 ms snap back →
  /// 350 ms slide left → 250 ms snap back. All easings: easeInOut.
  double _previewOffset(double cardWidth, double progress) {
    const totalMs = 1600.0;
    final t = progress * totalMs;
    final peak = cardWidth * _previewPeakFactor;
    const waitEnd = 400.0;
    const rightOutEnd = waitEnd + 350; // 750
    const rightBackEnd = rightOutEnd + 250; // 1000
    const leftOutEnd = rightBackEnd + 350; // 1350
    // leftBackEnd = 1600
    if (t < waitEnd) return 0;
    if (t < rightOutEnd) {
      final p = (t - waitEnd) / 350;
      return Curves.easeInOut.transform(p) * peak;
    }
    if (t < rightBackEnd) {
      final p = (t - rightOutEnd) / 250;
      return Curves.easeInOut.transform(1 - p) * peak;
    }
    if (t < leftOutEnd) {
      final p = (t - rightBackEnd) / 350;
      return -Curves.easeInOut.transform(p) * peak;
    }
    final p = (t - leftOutEnd) / 250;
    return -Curves.easeInOut.transform(1 - p) * peak;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = constraints.maxWidth;
          final dx = _effectiveDx(cardWidth);
          final rotation = (dx / cardWidth) * _maxDragRotationFactor;
          final tintOpacity =
              (dx.abs() / (cardWidth * _commitDistanceFactor))
                      .clamp(0.0, 1.0) *
                  _maxTintOpacity;
          final tintColor = dx >= 0 ? Colors.green : Colors.red;
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanUpdate: _onPanUpdate,
            onPanEnd: (d) => _onPanEnd(d, cardWidth),
            child: Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.rotate(
                angle: rotation,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    CardBody(card: widget.card),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: tintOpacity,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: ColoredBox(color: tintColor),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
