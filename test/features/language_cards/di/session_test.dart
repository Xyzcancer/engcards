import 'package:eng_cards_test_project/features/language_cards/di/cards_repository_provider.dart';
import 'package:eng_cards_test_project/features/language_cards/di/session_providers.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/answer.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/card.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/swipe_direction.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/repositories/cards_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns the supplied list verbatim every call — no generation, no
/// shuffle. Tests of the Session notifier need a stable, known deck.
class FakeCardsRepository implements CardsRepository {
  FakeCardsRepository(this._cards);

  final List<Card> _cards;

  @override
  List<Card> initialDeck() => List.unmodifiable(_cards);
}

const _doll = Card('Doll', 'кукла', isCorrect: true);
const _ball = Card('Ball', 'стол', isCorrect: false);
const _window = Card('Window', 'окно', isCorrect: true);
const _chair = Card('Chair', 'дерево', isCorrect: false);

ProviderContainer _containerWith(List<Card> cards) {
  final container = ProviderContainer(
    overrides: [
      cardsRepositoryProvider.overrideWith((ref) => FakeCardsRepository(cards)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('Session / build', () {
    test('initial state has zero streaks and empty history', () {
      final c = _containerWith([_doll, _ball, _window, _chair]);
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 0);
      expect(s.history, isEmpty);
      expect(s.deck.length, 4);
      expect(s.accuracy, isNull);
      expect(s.isExhausted, isFalse);
    });
  });

  group('Session / answer streak math', () {
    test('right swipe on correct pair → right answer, streak grows', () {
      final c = _containerWith([_doll, _window]);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.right);
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 1);
      expect(s.bestStreak, 1);
      expect(s.history, [Answer.right]);
      expect(s.deck.length, 1);
    });

    test('left swipe on wrong pair → right answer, streak grows', () {
      final c = _containerWith([_ball, _chair]);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.left);
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 1);
      expect(s.history, [Answer.right]);
    });

    test('right swipe on wrong pair → wrong answer, streak resets', () {
      final c = _containerWith([_doll, _ball]);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.right);
      expect(c.read(sessionProvider).currentStreak, 1);
      // Now Ball→стол is on top; user claims correct (right swipe) → wrong.
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.right);
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 1);
      expect(s.history, [Answer.right, Answer.wrong]);
    });

    test('left swipe on correct pair → wrong answer, streak resets', () {
      final c = _containerWith([_ball, _doll]);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.left);
      expect(c.read(sessionProvider).currentStreak, 1);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.left);
      final s = c.read(sessionProvider);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 1);
    });
  });

  group('Session / invariants', () {
    test('bestStreak is monotonic non-decreasing', () {
      final c = _containerWith([_doll, _window, _ball, _doll, _ball]);
      final n = c.read(sessionProvider.notifier);
      n.answer(direction: SwipeDirection.right); // Doll right → right
      n.answer(direction: SwipeDirection.right); // Window right → right
      expect(c.read(sessionProvider).bestStreak, 2);
      n.answer(direction: SwipeDirection.left);  // Ball left → right (3)
      expect(c.read(sessionProvider).bestStreak, 3);
      n.answer(direction: SwipeDirection.left);  // Doll left → wrong, reset
      expect(c.read(sessionProvider).currentStreak, 0);
      expect(c.read(sessionProvider).bestStreak, 3); // unchanged
    });

    test('correctCount + wrongCount equals history.length', () {
      final c = _containerWith([_doll, _ball, _window, _chair]);
      final n = c.read(sessionProvider.notifier);
      n.answer(direction: SwipeDirection.right); // right
      n.answer(direction: SwipeDirection.right); // wrong
      n.answer(direction: SwipeDirection.right); // right
      final s = c.read(sessionProvider);
      expect(s.correctCount + s.wrongCount, s.history.length);
    });

    test('accuracy returns null when history is empty', () {
      final c = _containerWith([_doll, _window]);
      expect(c.read(sessionProvider).accuracy, isNull);
    });

    test('accuracy is correctCount / history.length when non-empty', () {
      final c = _containerWith([_doll, _ball, _window]);
      final n = c.read(sessionProvider.notifier);
      n.answer(direction: SwipeDirection.right); // right
      n.answer(direction: SwipeDirection.right); // wrong
      n.answer(direction: SwipeDirection.right); // right
      expect(c.read(sessionProvider).accuracy, closeTo(2 / 3, 1e-9));
    });
  });

  group('Session / exhaustion', () {
    test('isExhausted becomes true after the last card is resolved', () {
      final c = _containerWith([_doll]);
      expect(c.read(sessionProvider).isExhausted, isFalse);
      c.read(sessionProvider.notifier).answer(direction: SwipeDirection.right);
      expect(c.read(sessionProvider).isExhausted, isTrue);
      expect(c.read(sessionProvider).deck, isEmpty);
    });
  });

  group('Session / restart', () {
    test('restart clears history and streaks, refills deck', () {
      final c = _containerWith([_doll, _ball]);
      final n = c.read(sessionProvider.notifier);
      n.answer(direction: SwipeDirection.right);
      n.answer(direction: SwipeDirection.right);
      expect(c.read(sessionProvider).history.length, 2);
      n.restart();
      final s = c.read(sessionProvider);
      expect(s.history, isEmpty);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 0);
      expect(s.deck.length, 2);
    });
  });
}
