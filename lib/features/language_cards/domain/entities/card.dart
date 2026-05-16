/// A single (foreign-word, candidate-translation, ground-truth) entry
/// shown to the learner on the cards screen.
class Card {
  const Card(this.foreign, this.translation, {required this.isCorrect});

  /// English word at the top of the card.
  final String foreign;

  /// Candidate Russian translation under it.
  final String translation;

  /// Ground truth — true if [translation] actually matches [foreign].
  final bool isCorrect;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Card &&
          runtimeType == other.runtimeType &&
          foreign == other.foreign &&
          translation == other.translation &&
          isCorrect == other.isCorrect;

  @override
  int get hashCode => Object.hash(foreign, translation, isCorrect);

  @override
  String toString() => 'Card($foreign → $translation, isCorrect: $isCorrect)';
}
