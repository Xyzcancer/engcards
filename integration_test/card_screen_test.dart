// Card-screen mechanics: swipe commit thresholds (distance + velocity),
// snap-back below threshold, streak math via UI, deck exhaustion +
// EmptyState. Uses patrolWidgetTest (no native config needed) per
// [[Patrol Integration Testing]] / [[Unit Testing Guide]].

import 'package:eng_cards_test_project/app.dart';
import 'package:eng_cards_test_project/features/language_cards/di/cards_repository_provider.dart';
import 'package:eng_cards_test_project/features/language_cards/di/session_providers.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/card.dart'
    as domain;
import 'package:eng_cards_test_project/features/language_cards/domain/repositories/cards_repository.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/cards/widgets/card_stack.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/cards/widgets/empty_state.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/cards/widgets/swipeable_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:patrol_finders/patrol_finders.dart';

class _FakeCardsRepository implements CardsRepository {
  _FakeCardsRepository(this._cards);

  final List<domain.Card> _cards;

  @override
  List<domain.Card> initialDeck() => List.unmodifiable(_cards);
}

const _doll = domain.Card('Doll', 'кукла', isCorrect: true);
const _ball = domain.Card('Ball', 'стол', isCorrect: false);
const _window = domain.Card('Window', 'окно', isCorrect: true);
const _chair = domain.Card('Chair', 'дерево', isCorrect: false);

// Use the device's real screen — fullscreen on iPhone matches what
// the user sees, no awkward black borders around a 400×800 inset.
// Commit threshold = 25 % of card body width; 300 px crosses on any
// iPhone, 40 px stays below on widths up to 160 (well above iPhone).
const _commitDistance = Offset(300, 0);
const _belowThresholdDistance = Offset(40, 0);

Future<ProviderContainer> _pumpApp(
  PatrolTester $,
  List<domain.Card> deck,
) async {
  final container = ProviderContainer(
    overrides: [
      cardsRepositoryProvider
          .overrideWith((ref) => _FakeCardsRepository(deck)),
    ],
  );
  addTearDown(container.dispose);
  await $.pumpWidgetAndSettle(
    UncontrolledProviderScope(
      container: container,
      child: const App(),
    ),
  );
  return container;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  patrolWidgetTest(
    'top of stack shows the first deck card',
    (PatrolTester $) async {
      await _pumpApp($, [_doll, _ball, _window]);
      expect($('Doll'), findsOneWidget);
      expect($('кукла'), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'right swipe past distance threshold commits and advances deck',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window]);
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();

      expect(c.read(sessionProvider).currentStreak, 1);
      expect(c.read(sessionProvider).deck.length, 2);
      expect($('Ball'), findsOneWidget);
      expect($('Doll'), findsNothing);
    },
  );

  patrolWidgetTest(
    'left swipe past distance threshold commits in opposite direction',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_ball, _chair, _doll]);
      await $.tester.drag(find.byType(SwipeableCard), -_commitDistance);
      await $.pumpAndSettle();

      // Ball→стол is wrong; left swipe = "I claim wrong" → correct judgment.
      expect(c.read(sessionProvider).currentStreak, 1);
      expect(c.read(sessionProvider).deck.length, 2);
      expect($('Chair'), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'release below distance threshold snaps back without recording answer',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball]);
      await $.tester.drag(find.byType(SwipeableCard), _belowThresholdDistance);
      await $.pumpAndSettle();

      expect(c.read(sessionProvider).history, isEmpty);
      expect(c.read(sessionProvider).currentStreak, 0);
      expect(c.read(sessionProvider).deck.length, 2);
      expect($('Doll'), findsOneWidget); // still on top
    },
  );

  patrolWidgetTest(
    'high-velocity short fling commits even below distance threshold',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball]);
      await $.tester.fling(
        find.byType(SwipeableCard),
        const Offset(60, 0),
        2000, // px/s, well above 800 commit-velocity
      );
      await $.pumpAndSettle();

      expect(c.read(sessionProvider).history.length, 1);
      expect(c.read(sessionProvider).deck.length, 1);
    },
  );

  patrolWidgetTest(
    'streak resets to 0 on a wrong answer; bestStreak preserved',
    (PatrolTester $) async {
      // Doll is correct; Ball→стол is wrong.
      // Plan: right on Doll → streak 1; right on Ball (claiming correct
      // for a wrong pair) → wrong → streak 0, best stays 1.
      final c = await _pumpApp($, [_doll, _ball, _window]);
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      expect(c.read(sessionProvider).currentStreak, 1);

      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 1);
    },
  );

  patrolWidgetTest(
    'streak grows monotonically across multiple right answers',
    (PatrolTester $) async {
      // All three: a correct + a wrong + a correct, where each user swipe
      // matches ground truth → all three are Answer.right → streak grows
      // to 3.
      final c = await _pumpApp($, [_doll, _ball, _window]);
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), -_commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();

      final s = c.read(sessionProvider);
      expect(s.currentStreak, 3);
      expect(s.bestStreak, 3);
      expect(s.history.length, 3);
    },
  );

  patrolWidgetTest(
    'exhausting the deck reveals EmptyState with restart CTA',
    (PatrolTester $) async {
      await _pumpApp($, [_doll, _ball]);
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();

      expect($(EmptyState), findsOneWidget);
      expect($('Колода пройдена'), findsOneWidget);
      expect($('Начать заново'), findsOneWidget);
      expect($(CardStack), findsNothing);
    },
  );

  patrolWidgetTest(
    'tapping "Начать заново" in EmptyState brings back a fresh deck',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball]);
      // Exhaust deck.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      expect($(EmptyState), findsOneWidget);

      await $(#restart_button).tap();
      await $.pumpAndSettle();

      final s = c.read(sessionProvider);
      // Entire session state PERSISTS across restart — only the deck
      // resets. Doll(right) + Ball(wrong-claimed-right) → history 2,
      // current 0, best 1.
      expect(s.history.length, 2);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 1);
      expect(s.deck.length, 2);
      expect($(EmptyState), findsNothing);
      expect($(CardStack), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'AppBar streak counter reflects current streak after answers',
    (PatrolTester $) async {
      await _pumpApp($, [_doll, _ball, _window]);
      // Initial: streak 0
      expect($('Стрик: '), findsOneWidget);

      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();

      // After 1 right answer there should be a "1" rendered inside the
      // AppBar's TweenAnimationBuilder.
      final streakNumberInAppBar = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('1'),
      );
      expect(streakNumberInAppBar, findsOneWidget);
    },
  );

  // ===== Edge: rapid second swipe during exit animation =====
  // The exiting card is in _Mode.exiting and ignores new gestures
  // (`_onPanUpdate` early-returns). Verifies no double-count, no skip.
  patrolWidgetTest(
    'second drag during exit animation is ignored — no double-count',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window, _chair]);
      // First swipe.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      // Do NOT settle — only advance enough that the exit animation is
      // still in progress (exit is 250 ms). At 100 ms the old card is
      // still on screen in _Mode.exiting.
      await $.tester.pump(const Duration(milliseconds: 100));
      // Attempt second drag while first is mid-flight.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      // Now let everything settle.
      await $.pumpAndSettle();
      // Only the first swipe should have produced an answer.
      expect(c.read(sessionProvider).history.length, 1);
      // Deck should have advanced by exactly one card.
      expect(c.read(sessionProvider).deck.length, 3);
      // Top card after the single committed swipe is _ball.
      expect($('Ball'), findsOneWidget);
    },
  );

  // ===== US3 #1: visual feedback during drag (translate + tint) =====
  patrolWidgetTest(
    'mid-drag, the card translates and the tint becomes visible',
    (PatrolTester $) async {
      await _pumpApp($, [_doll, _ball, _window]);
      final cardCenter = $.tester.getCenter(find.byType(SwipeableCard));
      final gesture = await $.tester.startGesture(cardCenter);
      // Move the card 80 px right — past the rotation/tint application
      // range but below the 25 % commit threshold (~92 px on 368-px body).
      await gesture.moveBy(const Offset(80, 0));
      await $.pump();

      // Translate: at least one Transform inside SwipeableCard has a
      // non-zero x translation (entry(0,3) of the 4×4 matrix).
      final transforms = $.tester
          .widgetList<Transform>(
            find.descendant(
              of: find.byType(SwipeableCard),
              matching: find.byType(Transform),
            ),
          )
          .toList();
      expect(
        transforms.any((t) => t.transform.entry(0, 3).abs() > 0),
        isTrue,
        reason: 'Transform.translate should reflect the drag offset',
      );
      // Rotation: at least one Transform has a non-zero off-diagonal
      // entry, indicating rotation was applied.
      expect(
        transforms.any((t) => t.transform.entry(0, 1).abs() > 0),
        isTrue,
        reason: 'Transform.rotate should apply a non-zero angle',
      );

      // Tint: at least one Opacity inside SwipeableCard has opacity > 0.
      final opacities = $.tester
          .widgetList<Opacity>(
            find.descendant(
              of: find.byType(SwipeableCard),
              matching: find.byType(Opacity),
            ),
          )
          .toList();
      expect(
        opacities.any((o) => o.opacity > 0),
        isTrue,
        reason: 'Tint overlay should fade in proportionally to drag',
      );

      await gesture.up();
      await $.pumpAndSettle();
    },
  );
}
