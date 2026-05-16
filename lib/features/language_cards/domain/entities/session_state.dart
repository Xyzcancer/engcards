import 'answer.dart';
import 'card.dart';

/// Immutable per-session value object, owned by the [Session] notifier.
class SessionState {
  SessionState({
    required List<Card> deck,
    required List<Answer> history,
    required this.currentStreak,
    required this.bestStreak,
  })  : assert(currentStreak >= 0, 'currentStreak must be non-negative'),
        assert(
          bestStreak >= currentStreak,
          'bestStreak must be >= currentStreak',
        ),
        deck = List.unmodifiable(deck),
        history = List.unmodifiable(history);

  factory SessionState.initial(List<Card> deck) => SessionState(
        deck: deck,
        history: const <Answer>[],
        currentStreak: 0,
        bestStreak: 0,
      );

  /// Remaining cards, top of stack at `deck.first`.
  final List<Card> deck;

  /// Ordered list of resolved answers since session start.
  final List<Answer> history;

  /// Count of consecutive [Answer.right] at the tail of [history].
  final int currentStreak;

  /// Maximum value [currentStreak] has reached this session.
  final int bestStreak;

  int get correctCount =>
      history.where((a) => a == Answer.right).length;

  int get wrongCount =>
      history.where((a) => a == Answer.wrong).length;

  /// Returns null when no answers have been recorded yet — drives the
  /// zero-state UI on the progress screen so no NaN% appears.
  double? get accuracy =>
      history.isEmpty ? null : correctCount / history.length;

  bool get isExhausted => deck.isEmpty;

  SessionState copyWith({
    List<Card>? deck,
    List<Answer>? history,
    int? currentStreak,
    int? bestStreak,
  }) =>
      SessionState(
        deck: deck ?? this.deck,
        history: history ?? this.history,
        currentStreak: currentStreak ?? this.currentStreak,
        bestStreak: bestStreak ?? this.bestStreak,
      );
}
