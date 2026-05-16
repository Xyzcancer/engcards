import '../entities/card.dart';

/// Source of decks for a new session.
///
/// Each invocation MUST return >=20 cards, MUST include at least one
/// `isCorrect: true` and one `isCorrect: false`, and MAY return a
/// different deck on each call (the production implementation does).
abstract class CardsRepository {
  List<Card> initialDeck();
}
