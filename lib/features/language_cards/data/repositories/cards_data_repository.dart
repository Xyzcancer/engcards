import 'dart:math';

import '../../domain/entities/card.dart';
import '../../domain/repositories/cards_repository.dart';
import '../datasources/vocabulary.dart';

/// Generates a deck per session by sampling all vocabulary entries and
/// flipping ~half of them to "wrong" by replacing the translation with
/// another vocab entry's translation. See research.md R7 for rationale.
class CardsDataRepository implements CardsRepository {
  CardsDataRepository({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Half of vocabulary becomes "wrong" cards.
  static const int _wrongShareDenominator = 2;

  @override
  List<Card> initialDeck() {
    final indices = List<int>.generate(vocabulary.length, (i) => i)
      ..shuffle(_random);
    final wrongCount = vocabulary.length ~/ _wrongShareDenominator;
    final wrongIndices = indices.take(wrongCount).toSet();

    final translations =
        vocabulary.map((e) => e.$2).toList(growable: false);

    final cards = <Card>[];
    for (var i = 0; i < vocabulary.length; i++) {
      final (foreign, correctTranslation) = vocabulary[i];
      if (wrongIndices.contains(i)) {
        cards.add(
          Card(
            foreign,
            _pickWrongTranslation(correctTranslation, translations),
            isCorrect: false,
          ),
        );
      } else {
        cards.add(Card(foreign, correctTranslation, isCorrect: true));
      }
    }
    // Final shuffle so wrong and correct cards interleave in viewing order.
    cards.shuffle(_random);
    return cards;
  }

  /// Picks a translation that is NOT the supplied [correctTranslation],
  /// guaranteeing no accidental real-pair match.
  String _pickWrongTranslation(
    String correctTranslation,
    List<String> pool,
  ) {
    String pick;
    do {
      pick = pool[_random.nextInt(pool.length)];
    } while (pick == correctTranslation);
    return pick;
  }
}
