// FR-002 / SC-001: exercises the real CardsDataRepository (no fake) to
// assert the algorithm produces a usable deck — minimum size and both
// answer classes present.

import 'dart:math';

import 'package:eng_cards_test_project/features/language_cards/data/repositories/cards_data_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real CardsDataRepository.initialDeck — size and class mix',
      (WidgetTester tester) async {
    final repo = CardsDataRepository(random: Random(42));
    final deck = repo.initialDeck();

    expect(
      deck.length,
      greaterThanOrEqualTo(20),
      reason: 'FR-002: deck must contain >=20 cards',
    );
    expect(
      deck.any((c) => c.isCorrect),
      isTrue,
      reason: 'FR-002: deck must contain at least one correct card',
    );
    expect(
      deck.any((c) => !c.isCorrect),
      isTrue,
      reason: 'FR-002: deck must contain at least one wrong card',
    );

    // No "wrong" card accidentally has the correct translation —
    // the wrong-translation picker guarantees this.
    for (final card in deck.where((c) => !c.isCorrect)) {
      final correctPair = deck.firstWhere(
        (c) => c.isCorrect && c.foreign == card.foreign,
        orElse: () => card,
      );
      if (correctPair != card) {
        expect(
          card.translation,
          isNot(equals(correctPair.translation)),
          reason: 'wrong cards must not coincidentally match the true pair',
        );
      }
    }
  });

  testWidgets('different seeds produce different shuffles',
      (WidgetTester tester) async {
    final a = CardsDataRepository(random: Random(1)).initialDeck();
    final b = CardsDataRepository(random: Random(2)).initialDeck();
    // Equal sets, different order.
    expect(a.length, equals(b.length));
    final foreignA = a.map((c) => c.foreign).toList();
    final foreignB = b.map((c) => c.foreign).toList();
    expect(foreignA, isNot(equals(foreignB)));
  });
}
