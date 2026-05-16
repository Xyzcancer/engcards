import 'dart:math';

import 'package:eng_cards_test_project/features/language_cards/data/datasources/vocabulary.dart';
import 'package:eng_cards_test_project/features/language_cards/data/repositories/cards_data_repository.dart';
import 'package:eng_cards_test_project/features/language_cards/domain/entities/card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CardsDataRepository / structural invariants', () {
    final deck = CardsDataRepository(random: Random(42)).initialDeck();

    test('deck length equals vocabulary length (>= 20)', () {
      expect(deck.length, vocabulary.length);
      expect(deck.length, greaterThanOrEqualTo(20));
    });

    test('contains at least one isCorrect=true and one isCorrect=false', () {
      expect(deck.any((c) => c.isCorrect), isTrue);
      expect(deck.any((c) => !c.isCorrect), isTrue);
    });

    test('every isCorrect=true card is a real vocabulary pair', () {
      final realPairs = vocabulary
          .map((e) => (e.$1, e.$2))
          .toSet();
      for (final c in deck.where((c) => c.isCorrect)) {
        expect(
          realPairs.contains((c.foreign, c.translation)),
          isTrue,
          reason: '${c.foreign} → ${c.translation} should be a real pair',
        );
      }
    });

    test('no isCorrect=false card forms an accidental real pair', () {
      for (final c in deck.where((c) => !c.isCorrect)) {
        final realTranslation =
            vocabulary.firstWhere((e) => e.$1 == c.foreign).$2;
        expect(
          c.translation,
          isNot(equals(realTranslation)),
          reason:
              '${c.foreign} → ${c.translation} would be a real pair (false negative)',
        );
      }
    });
  });

  group('CardsDataRepository / determinism', () {
    test('same seed produces identical decks', () {
      final a = CardsDataRepository(random: Random(1)).initialDeck();
      final b = CardsDataRepository(random: Random(1)).initialDeck();
      expect(_signature(a), _signature(b));
    });

    test('different seeds produce different decks', () {
      final a = CardsDataRepository(random: Random(1)).initialDeck();
      final b = CardsDataRepository(random: Random(2)).initialDeck();
      expect(_signature(a), isNot(equals(_signature(b))));
    });
  });
}

List<String> _signature(List<Card> deck) => deck
    .map((c) => '${c.foreign}|${c.translation}|${c.isCorrect}')
    .toList(growable: false);
