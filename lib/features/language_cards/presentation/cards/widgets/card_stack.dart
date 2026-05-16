import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../domain/entities/card.dart' as domain;
import '../../../domain/entities/swipe_direction.dart';
import 'card_body.dart';
import 'swipeable_card.dart';

/// Renders the top card (interactive [SwipeableCard]) over a static peek
/// of the second-from-top card. On commit the peek card animates in
/// lockstep with the top card's exit (250 ms) from `scale 0.95 +
/// offset y:+8` to `scale 1.0 + offset zero` — research R2.
class CardStack extends StatefulWidget {
  const CardStack({
    super.key,
    required this.topCard,
    required this.peekCard,
    required this.onCommit,
    this.showPreview = false,
  });

  final domain.Card topCard;
  final domain.Card? peekCard;
  final void Function(SwipeDirection direction) onCommit;
  final bool showPreview;

  @override
  State<CardStack> createState() => _CardStackState();
}

class _CardStackState extends State<CardStack>
    with SingleTickerProviderStateMixin {
  static const Duration _incomingDuration = Duration(milliseconds: 250);
  static const double _peekScaleStart = 0.95;
  static const double _peekOffsetYStart = 8;

  late final AnimationController _incomingCtrl;

  @override
  void initState() {
    super.initState();
    // Eager initialization for the same reason SwipeableCard does it —
    // avoid lazy Ticker creation during dispose.
    _incomingCtrl = AnimationController(
      duration: _incomingDuration,
      vsync: this,
    )..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void didUpdateWidget(CardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When the top card identity changes (new card arrived after a
    // commit), reset the incoming animation back to its peek rest
    // position so the new peek card sits where it should.
    if (oldWidget.topCard != widget.topCard) {
      _incomingCtrl.reset();
    }
  }

  @override
  void dispose() {
    _incomingCtrl.dispose();
    super.dispose();
  }

  void _onSwipeCommitStart(SwipeDirection _) {
    _incomingCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _incomingCtrl.value;
    final peekScale =
        lerpDouble(_peekScaleStart, 1.0, progress) ?? _peekScaleStart;
    final peekOffsetY =
        lerpDouble(_peekOffsetYStart, 0, progress) ?? _peekOffsetYStart;
    return Stack(
      alignment: Alignment.center,
      children: [
        if (widget.peekCard != null)
          Transform.translate(
            offset: Offset(0, peekOffsetY),
            child: Transform.scale(
              scale: peekScale,
              child: IgnorePointer(child: CardBody(card: widget.peekCard!)),
            ),
          ),
        SwipeableCard(
          // Key forces a fresh State whenever the top card identity
          // changes, so SwipeableCard's didUpdateWidget reset path
          // always runs even if Flutter would otherwise reuse the State.
          key: ValueKey(widget.topCard),
          card: widget.topCard,
          showPreview: widget.showPreview,
          onCommitStart: _onSwipeCommitStart,
          onCommit: widget.onCommit,
        ),
      ],
    );
  }
}
