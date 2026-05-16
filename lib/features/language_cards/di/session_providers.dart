import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/entities/answer.dart';
import '../domain/entities/session_state.dart';
import '../domain/entities/swipe_direction.dart';
import 'cards_repository_provider.dart';

part 'session_providers.g.dart';

@Riverpod(keepAlive: true)
class Session extends _$Session {
  @override
  SessionState build() {
    final deck = ref.read(cardsRepositoryProvider).initialDeck();
    return SessionState.initial(deck);
  }

  void answer({required SwipeDirection direction}) {
    assert(!state.isExhausted, 'Cannot answer when deck is exhausted');
    final top = state.deck.first;
    final claimedCorrect = direction == SwipeDirection.right;
    final outcome =
        top.isCorrect == claimedCorrect ? Answer.right : Answer.wrong;

    final newHistory = [...state.history, outcome];
    final newStreak =
        outcome == Answer.right ? state.currentStreak + 1 : 0;
    final newBest =
        newStreak > state.bestStreak ? newStreak : state.bestStreak;

    state = state.copyWith(
      deck: state.deck.skip(1).toList(),
      history: newHistory,
      currentStreak: newStreak,
      bestStreak: newBest,
    );
  }

  void restart() {
    // Session = app lifetime. Restart hands out a fresh deck but every
    // other piece of state (history, streaks, counters) carries over so
    // the Progress screen reflects the whole session, not just the
    // current deck.
    final deck = ref.read(cardsRepositoryProvider).initialDeck();
    state = state.copyWith(deck: deck);
  }
}
