# Contract — Session State

The only contract this project exposes is the in-process API of the
`Session` Riverpod notifier (codegen'd from `@riverpod class Session
extends _$Session`). The presentation layer reads it via
`ref.watch(sessionProvider)` and mutates it through public methods on
`ref.read(sessionProvider.notifier)`. Tests exercise it through a
`ProviderContainer` with `cardsRepositoryProvider` overridden by a
`FakeCardsRepository` per [[Unit Testing Guide]].

This is **not** an external/public API — it is the internal interface
between the `presentation/` layer and `di/`. Per the `/speckit-plan`
Phase-1 guidance ("UI contracts for applications"), making it explicit
gives implementation and tests a concrete target.

## Provider

Generated from `@riverpod class Session extends _$Session`:

```dart
@riverpod
class Session extends _$Session {
  @override
  SessionState build() {
    // initialDeck() returns a fresh, fully-shuffled deck; no extra shuffle here.
    final deck = ref.read(cardsRepositoryProvider).initialDeck();
    return SessionState.initial(deck);
  }

  void answer({required SwipeDirection direction}) { /* see below */ }

  void restart() { /* see below */ }
}
```

The generator produces `sessionProvider` (an `AutoDisposeNotifierProvider`,
or non-autoDispose if annotated `@Riverpod(keepAlive: true)` — see below).

**Lifetime**: `@Riverpod(keepAlive: true)` so that switching tabs in the
go_router `StatefulShellRoute.indexedStack` shell does not destroy the
session. The provider lives in the `ProviderScope` at the root of the
app and survives bottom-nav switches. It does NOT survive a process
restart — that is the spec's "no persistence between sessions"
guarantee, made structural.

## Public methods

### `Session.build()`

Generated override. Reads a freshly-generated deck from
`cardsRepositoryProvider.initialDeck()` and returns
`SessionState.initial(deck)` — no shuffle, no transformation. The
deck arrives already shuffled and mix-balanced (see
[data-model.md](../data-model.md#cardsdatarepository-concrete-data)).

**Postconditions**:
- `state.deck.length >= 20`
- `state.deck` contains at least one card with `isCorrect: true` and at least one with `isCorrect: false` (guaranteed by repository generation)
- `state.history.isEmpty`
- `state.currentStreak == 0`
- `state.bestStreak == 0`

### `void answer({required SwipeDirection direction})`

Called by `SwipeableCard` exactly once per committed swipe — never on
snap-back. Resolves the top card against the user's claim and advances
the deck.

**Preconditions**:
- `!state.isExhausted` (the UI must not call `answer()` when the deck
  is empty; it should be showing the empty state instead).

**Behavior**:
- Let `claimedCorrect = (direction == SwipeDirection.right)`.
- Let `outcome = (state.deck.first.isCorrect == claimedCorrect)
  ? Answer.right
  : Answer.wrong`.
- Append `outcome` to `history`.
- If `outcome == Answer.right`: `currentStreak += 1`,
  `bestStreak = max(bestStreak, currentStreak)`.
- If `outcome == Answer.wrong`: `currentStreak = 0`
  (`bestStreak` unchanged).
- Drop `state.deck.first` from `deck`.
- Emit the new state by assigning `state = ...`.

**Postconditions**:
- `state.history.length == old.history.length + 1`
- `state.deck.length == old.deck.length - 1`
- Invariants from `data-model.md#invariants` still hold.

### `void restart()`

Called by the empty-state "начать заново" CTA. Replaces the entire
state with a fresh `SessionState` equivalent to what `build()`
produces.

**Behavior**: calls `cardsRepositoryProvider.initialDeck()` again
(which re-runs the generation algorithm) and assigns
`state = SessionState.initial(newDeck)`. Because the repository
generates a new deck per call — different "wrong" picks AND different
order — the new session is **materially different** from the previous
one, not just a re-shuffle of the same cards.

**Postconditions**: identical to `build()`'s. With high probability,
the deck is composition-different from the previous session (different
subset of vocabulary entries flipped to wrong, different wrong-translation
picks for those).

## Types referenced

- `SwipeDirection { left, right }` — UI-level value enum, lives in
  `lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart`
  (or a shared `presentation/cards/types.dart` if reused). Distinct from
  `Answer` because a swipe is a user *action*, while `Answer` is the
  *outcome* once compared against ground truth.
- `SessionState`, `Answer`, `Card` — defined in `data-model.md`.

## `ref` interactions

Reads:
- Inside `build()`: `ref.read(cardsRepositoryProvider).initialDeck()`.
  Synchronous; the repository is sync.

Listens (consumers, not the notifier itself):
- `CardsPage`: `ref.listen(sessionProvider, (prev, next) { ... })` for
  haptic side effects on a new committed answer. The listener compares
  `prev.history.length` to `next.history.length`; if it grew and the
  last entry is `Answer.right` → `HapticFeedback.lightImpact()`;
  otherwise `mediumImpact()`. The haptic side effect lives *outside*
  the notifier so the notifier stays free of `flutter/*` imports
  ([[Clean Architecture]] dependency rule).

## What this contract excludes (deliberate)

- **No async/Future surface.** The session is in-process; everything is
  synchronous. Adding a `Future<void>` for `answer()` would be
  speculative future-proofing — explicitly avoided.
- **No error type.** The preconditions above are enforceable by the UI
  (the UI never offers `answer()` when `isExhausted`), so the notifier
  uses `assert(!state.isExhausted)` in debug. A precondition violation
  is a bug, not a runtime state.
- **No serialization.** No persistence is in scope, so no
  `toJson`/`fromJson`. Adding it would invite reviewer confusion
  ("where does this get written?"). If persistence is ever added, this
  contract grows; until then, it stays minimal.
- **No `BuildContext` parameter** on any notifier method ([[Flutter
  Rules]]). All navigation lives in widgets or goes through
  `appRouterProvider`.
