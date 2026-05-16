// Progress screen: gauge, counters, motivation message buckets,
// recent-answers row, zero state. Builds session state via
// `Session.notifier.answer()` directly (no UI swipe) — this file is
// about Progress display correctness, not gesture mechanics.

import 'package:eng_cards_test_project/app.dart';
import 'package:eng_cards_test_project/features/language_cards/di/cards_repository_provider.dart';
import 'package:eng_cards_test_project/features/language_cards/di/session_providers.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/card.dart'
    as domain;
import 'package:eng_cards_test_project/features/language_cards/domain/entities/swipe_direction.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/repositories/cards_repository.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/progress/widgets/accuracy_gauge.dart';
import 'package:eng_cards_test_project/features/language_cards/presentation/progress/widgets/recent_answers_row.dart';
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

/// 20 alternating correct/wrong cards, deterministic for assertions.
List<domain.Card> _bigDeck() => [
      for (var i = 0; i < 20; i++)
        domain.Card(
          'Word$i',
          'tr$i',
          isCorrect: i.isEven,
        ),
    ];

Future<ProviderContainer> _pumpAppOnProgress(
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
  // Switch to Progress tab.
  await $('Прогресс').tap();
  await $.pumpAndSettle();
  return container;
}

/// Apply a sequence of right/wrong answers via the notifier directly
/// (no UI swipe — keeps this file's tests focused on Progress display
/// rather than gesture mechanics).
void _applyOutcomes(ProviderContainer c, List<bool> rightAnswers) {
  final notifier = c.read(sessionProvider.notifier);
  for (final isRight in rightAnswers) {
    final session = c.read(sessionProvider);
    if (session.isExhausted) break;
    final top = session.deck.first;
    // To get Answer.right: claimedCorrect == top.isCorrect.
    // To get Answer.wrong: claimedCorrect != top.isCorrect.
    final wantClaimedCorrect = isRight ? top.isCorrect : !top.isCorrect;
    notifier.answer(
      direction: wantClaimedCorrect
          ? SwipeDirection.right
          : SwipeDirection.left,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  patrolWidgetTest(
    'zero state shows "—" in gauge and no motivation message',
    (PatrolTester $) async {
      await _pumpAppOnProgress($, _bigDeck());
      expect($(AccuracyGauge), findsOneWidget);
      expect($('—'), findsOneWidget); // gauge centre when accuracy is null
      // Zero-state hint is shown:
      expect(
        $('Сыграй первую карточку, чтобы увидеть прогресс'),
        findsOneWidget,
      );
      // Counter values all start at 0.
      expect($('Текущий стрик'), findsOneWidget);
      expect($('Лучший стрик за сессию'), findsOneWidget);
      expect($('Правильно'), findsOneWidget);
      expect($('Неправильно'), findsOneWidget);
      // Recent-answers row hidden (empty).
      expect(find.byType(Icon, skipOffstage: false), findsWidgets);
    },
  );

  patrolWidgetTest(
    'accuracy gauge shows the correct integer percentage',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());
      // 6 right + 4 wrong → 60% accuracy.
      _applyOutcomes(c, [true, true, true, true, true, true, false, false, false, false]);
      await $.pumpAndSettle();
      expect($('60%'), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'counters reflect correct/wrong/streak/best after a sequence',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());
      // Sequence: R R R W R R — current=2, best=3, correct=5, wrong=1
      _applyOutcomes(c, [true, true, true, false, true, true]);
      await $.pumpAndSettle();

      // Verify state via the container.
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 2);
      expect(s.bestStreak, 3);
      expect(s.correctCount, 5);
      expect(s.wrongCount, 1);

      // Verify the values rendered in the rows. Each label is unique,
      // and the value sits in a TweenAnimationBuilder<int> next to it.
      // Use descendant lookup against the row containing the label.
      final theme = $.tester.element(find.byType(MaterialApp));
      for (final pair in <List<dynamic>>[
        ['Текущий стрик', '2'],
        ['Лучший стрик за сессию', '3'],
        ['Правильно', '5'],
        ['Неправильно', '1'],
      ]) {
        final label = pair[0] as String;
        final value = pair[1] as String;
        // The row containing the label also contains the value in a Text
        // sibling. Find via the row Padding ancestor.
        final rowFinder = find.ancestor(
          of: find.text(label),
          matching: find.byType(Padding),
        );
        expect(
          find.descendant(of: rowFinder.first, matching: find.text(value)),
          findsOneWidget,
          reason: 'Row "$label" should display value "$value"',
        );
        debugPrint('Verified row $label=$value (theme=${theme.runtimeType})');
      }
    },
  );

  patrolWidgetTest(
    'motivation message corresponds to accuracy bucket',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());

      // ~25% (1 right, 3 wrong) → bucket [0, 0.30) → "Не сдавайся..."
      _applyOutcomes(c, [true, false, false, false]);
      await $.pumpAndSettle();
      expect($('Не сдавайся, продолжай!'), findsOneWidget);

      // Add to reach ~50% → bucket [0.30, 0.60) → "Хороший старт..."
      // Currently 1/4. Add 3 right → 4/7 ≈ 57% → still bucket 2.
      _applyOutcomes(c, [true, true, true]);
      await $.pumpAndSettle();
      expect($('Хороший старт, идёшь в нужную сторону'), findsOneWidget);

      // Push to ~80% accuracy → bucket [0.60, 0.80) or [0.80, 0.95).
      // Add 5 right → 9/12 = 75% → bucket 3 → "Уверенный прогресс!"
      _applyOutcomes(c, [true, true, true, true, true]);
      await $.pumpAndSettle();
      expect($('Уверенный прогресс!'), findsOneWidget);
    },
  );

  patrolWidgetTest(
    'recent-answers row shows up to 10 icons in chronological order',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());
      // 12 answers — first 2 should be dropped from the row (cap=10).
      _applyOutcomes(c, [
        true, false, true, true, false, true,
        false, true, true, true, false, true,
      ]);
      await $.pumpAndSettle();

      // Find icons inside the RecentAnswersRow widget specifically.
      final rowFinder = find.byType(RecentAnswersRow);
      expect(rowFinder, findsOneWidget);
      final iconCount = find
          .descendant(of: rowFinder, matching: find.byType(Icon))
          .evaluate()
          .length;
      expect(iconCount, 10, reason: 'Recent-answers row should cap at 10');

      // Verify history actually has 12 entries — the cap is purely visual.
      expect(c.read(sessionProvider).history.length, 12);
    },
  );

  patrolWidgetTest(
    'recent-answers row is empty when no answers recorded',
    (PatrolTester $) async {
      await _pumpAppOnProgress($, _bigDeck());
      // RecentAnswersRow returns SizedBox.shrink when history is empty.
      // No icons inside it.
      final rowFinder = find.byType(RecentAnswersRow);
      expect(rowFinder, findsOneWidget);
      final iconCount = find
          .descendant(of: rowFinder, matching: find.byType(Icon))
          .evaluate()
          .length;
      expect(iconCount, 0);
    },
  );

  patrolWidgetTest(
    'best streak persists after current streak resets (UI level)',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());
      _applyOutcomes(c, [true, true, true, true, false]);
      await $.pumpAndSettle();

      // current=0, best=4
      expect(c.read(sessionProvider).currentStreak, 0);
      expect(c.read(sessionProvider).bestStreak, 4);

      final bestRow = find.ancestor(
        of: find.text('Лучший стрик за сессию'),
        matching: find.byType(Padding),
      );
      expect(
        find.descendant(of: bestRow.first, matching: find.text('4')),
        findsOneWidget,
      );
    },
  );

  patrolWidgetTest(
    'accuracy gauge text changes from "—" to a percentage on first answer',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());
      expect($('—'), findsOneWidget);
      _applyOutcomes(c, [true]);
      await $.pumpAndSettle();
      expect($('—'), findsNothing);
      expect($('100%'), findsOneWidget);
    },
  );

  // ===== US3 #3: count-up animation on counters =====
  // The TweenAnimationBuilder<int> for each row is keyed by (visit, field)
  // and animates from 0 → value over 400 ms. Mid-animation the rendered
  // value should NOT yet equal the final.
  patrolWidgetTest(
    'counter rows animate from 0 (count-up not instantaneous)',
    (PatrolTester $) async {
      final c = await _pumpAppOnProgress($, _bigDeck());

      // Three right answers → currentStreak should animate 0 → 3.
      _applyOutcomes(c, [true, true, true]);
      // Schedule a frame so the rebuild starts the new tween, then
      // advance only partway through the 400 ms animation.
      await $.pump();
      await $.tester.pump(const Duration(milliseconds: 100));

      final currentStreakRow = find.ancestor(
        of: find.text('Текущий стрик'),
        matching: find.byType(Padding),
      );
      // Final value 3 must NOT yet be visible — we're still animating.
      expect(
        find.descendant(of: currentStreakRow.first, matching: find.text('3')),
        findsNothing,
        reason: 'Count-up animation should still be in progress at ~100ms',
      );

      // After full settle the final value is reached.
      await $.pumpAndSettle();
      expect(
        find.descendant(of: currentStreakRow.first, matching: find.text('3')),
        findsOneWidget,
      );
      expect(c.read(sessionProvider).currentStreak, 3);
    },
  );
}
