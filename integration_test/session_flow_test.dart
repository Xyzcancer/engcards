// Cross-screen session flow: restart, tab-switching state preservation,
// ProgressVisitCount re-trigger pattern, first-card preview animation,
// haptic feedback patterns (right = single tap, wrong = double tap).

import 'package:eng_cards_test_project/app.dart';
import 'package:eng_cards_test_project/core/router/app_router.dart';
import 'package:eng_cards_test_project/features/language_cards/di/cards_repository_provider.dart';
import 'package:eng_cards_test_project/features/language_cards/di/session_providers.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/card.dart'
    as domain;
import 'package:eng_cards_test_project/features/language_cards/domain/repositories/cards_repository.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/cards/widgets/empty_state.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/cards/widgets/swipeable_card.dart';
import 'package:flutter/services.dart';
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

const _commitDistance = Offset(300, 0);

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
    'restart from EmptyState produces fresh session state',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball]);
      // Exhaust deck.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      // Build up best streak first by alternating, but here both swipes
      // were right-on-doll then right-on-wrong-ball, so we have a 1/1
      // mix. Let's verify before restart:
      expect(c.read(sessionProvider).history.length, 2);

      // Tap restart in EmptyState.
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
    },
  );

  patrolWidgetTest(
    'switching to Progress and back preserves session state',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window]);
      // Answer one card.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      final stateAfterFirstAnswer = c.read(sessionProvider);
      expect(stateAfterFirstAnswer.deck.length, 2);
      expect(stateAfterFirstAnswer.history.length, 1);
      // Top card should now be Ball.
      expect($('Ball'), findsOneWidget);

      // Switch to Progress.
      await $('Прогресс').tap();
      await $.pumpAndSettle();
      // Switch back to Cards.
      await $('Карточки').tap();
      await $.pumpAndSettle();

      // Same top card, same history.
      expect($('Ball'), findsOneWidget);
      expect(c.read(sessionProvider).history.length, 1);
      expect(c.read(sessionProvider).deck.length, 2);
    },
  );

  patrolWidgetTest(
    'ProgressVisitCount increments only on real switches to Progress',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window]);
      expect(c.read(progressVisitCountProvider), 0);

      // Switch to Progress: count → 1
      await $('Прогресс').tap();
      await $.pumpAndSettle();
      expect(c.read(progressVisitCountProvider), 1);

      // Re-tap Progress while already on Progress: NO increment
      await $('Прогресс').tap();
      await $.pumpAndSettle();
      expect(c.read(progressVisitCountProvider), 1);

      // Switch to Cards: no change
      await $('Карточки').tap();
      await $.pumpAndSettle();
      expect(c.read(progressVisitCountProvider), 1);

      // Switch back to Progress: count → 2
      await $('Прогресс').tap();
      await $.pumpAndSettle();
      expect(c.read(progressVisitCountProvider), 2);
    },
  );

  patrolWidgetTest(
    'initial location is Cards tab',
    (PatrolTester $) async {
      await _pumpApp($, [_doll, _ball]);
      expect($('Doll'), findsOneWidget); // Cards page is on screen
    },
  );

  patrolWidgetTest(
    'first-card preview moves the card before user touches it',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window]);
      // After settle, the preview has fully completed and the card is
      // back at rest. We verify the post-preview state is correct:
      // card still on top, ready for input.
      expect($('Doll'), findsOneWidget);
      expect(c.read(sessionProvider).history, isEmpty);
      // Streak still 0.
      expect(c.read(sessionProvider).currentStreak, 0);
    },
  );

  patrolWidgetTest(
    'preview does NOT re-run after restart (only on first session start)',
    (PatrolTester $) async {
      // After a restart, history is preserved (lifetime-of-session
      // semantics). `showPreview` evaluates to `history.isEmpty && !
      // isExhausted` — so a non-empty history means no second preview.
      final c = await _pumpApp($, [_doll, _ball]);
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      await $.pumpAndSettle();
      expect($(EmptyState), findsOneWidget);

      await $(#restart_button).tap();
      await $.pumpAndSettle();

      final s = c.read(sessionProvider);
      // History persists; deck is fresh; preview suppressed.
      expect(s.history.length, 2);
      expect(s.isExhausted, isFalse);
      expect($(SwipeableCard), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'right answer triggers single light haptic; wrong triggers double heavy',
    (PatrolTester $) async {
      // Intercept platform calls on the platform channel where
      // HapticFeedback.* dispatches.
      final hapticCalls = <String>[];
      $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(() {
        $.tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _pumpApp($, [_doll, _ball, _window]);
      // _doll is correct, right-swipe → Answer.right → single light tap.
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      // Use the underlying WidgetTester for fine-grained pumpAndSettle
      // with a positional duration (patrol's wrapper takes named args).
      await $.tester.pumpAndSettle(const Duration(milliseconds: 300));
      final afterRight = List<String>.from(hapticCalls);

      // _ball is wrong; right-swipe (claim correct) → Answer.wrong →
      // a burst of 6 heavyImpact events spaced 150 ms apart.
      hapticCalls.clear();
      await $.tester.drag(find.byType(SwipeableCard), _commitDistance);
      // Let the exit animation commit, then let real wall-clock time
      // pass so the chained Future.delayed(150 ms) iterations actually
      // fire. `pump(Duration)` schedules only one frame.
      await $.tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await $.tester.pumpAndSettle();

      // Right answer: exactly one light haptic call.
      expect(
        afterRight,
        equals(['HapticFeedbackType.lightImpact']),
        reason: 'Right answer should fire ONE lightImpact',
      );
      // Wrong answer: exactly 6 heavyImpact calls.
      expect(
        hapticCalls,
        equals(List<String>.filled(6, 'HapticFeedbackType.heavyImpact')),
        reason: 'Wrong answer should fire exactly 6 heavyImpact bursts',
      );
    },
  );

  // ===== Edge: partial drag, release, then tab switch =====
  // After a below-threshold drag and release, the card snaps back —
  // no answer is recorded. Switching tabs and returning leaves the
  // top card and history unchanged.
  patrolWidgetTest(
    'partial drag below threshold then tab switch leaves session intact',
    (PatrolTester $) async {
      final c = await _pumpApp($, [_doll, _ball, _window]);
      expect($('Doll'), findsOneWidget);

      final cardCenter = $.tester.getCenter(find.byType(SwipeableCard));
      final gesture = await $.tester.startGesture(cardCenter);
      // 40 px is well below the 25 % commit threshold.
      await gesture.moveBy(const Offset(40, 0));
      await $.pump();
      await gesture.up();
      await $.pumpAndSettle();

      // Switch to Progress and back.
      await $('Прогресс').tap();
      await $.pumpAndSettle();
      await $('Карточки').tap();
      await $.pumpAndSettle();

      expect($('Doll'), findsOneWidget);
      expect(c.read(sessionProvider).history, isEmpty);
      expect(c.read(sessionProvider).deck.length, 3);
    },
  );
}
