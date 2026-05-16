# Phase 1 — Data Model

All entities are framework-agnostic plain Dart (no Flutter imports) per
the [[Clean Architecture]] dependency rule. They live under
`lib/features/language_cards/domain/entities/`.

`SessionState` is immutable; mutations happen inside the `Session`
Riverpod notifier (`lib/features/language_cards/di/session_providers.dart`,
codegen'd from `@riverpod class Session extends _$Session`). Each call
to `answer()` / `restart()` emits a new `SessionState` instance.

## Entities

### Card

A single (foreign-word, candidate-translation, ground-truth) entry.

| Field          | Type     | Notes                                                              |
|----------------|----------|--------------------------------------------------------------------|
| `foreign`      | `String` | English word at the top of the card. Non-empty.                    |
| `translation`  | `String` | Candidate Russian translation under it. Non-empty.                 |
| `isCorrect`    | `bool`   | Ground truth: `true` if `translation` actually matches `foreign`.  |

Source: `Card` instances are **not** held in a static list — they are
**generated per session** by `CardsDataRepository.initialDeck()` (see
below). The static side of the data layer is the *vocabulary*: a const
list of `(foreign, translation)` correct pairs in
`lib/features/language_cards/data/datasources/vocabulary.dart`. The
vocabulary is the source of truth; the deck is derived from it.

The assignment's four illustrative examples are realised as follows
under the generation model:

| Assignment example | Origin in vocabulary | When it appears in a deck |
|---|---|---|
| `Doll → кукла` (correct) | `('Doll', 'кукла')` in vocab | when `Doll` is *not* flipped to wrong for that session |
| `Ball → стол` (wrong) | `('Ball', 'мяч')` AND `('Table', 'стол')` in vocab | when `Ball` is flipped to wrong AND the generator happens to pick `Table`'s translation |
| `Window → окно` (correct) | `('Window', 'окно')` in vocab | when `Window` is *not* flipped |
| `Chair → дерево` (wrong) | `('Chair', 'стул')` AND `('Tree', 'дерево')` in vocab | when `Chair` is flipped AND the generator happens to pick `Tree`'s translation |

The wrong examples are **emergent**, not literal — two consecutive
sessions can show `Ball → крыша` and then `Ball → мяч` as a correct
pair. This is the main reason the generative approach exists (see
[research.md R7](research.md#r7-sample-data-delivery--generative-deck-from-a-vocabulary)).

### Answer

Outcome of a single resolved swipe.

| Variant   | Meaning                                                              |
|-----------|----------------------------------------------------------------------|
| `right`   | The user swiped consistently with `Card.isCorrect` (right on `true`, or left on `false`). |
| `wrong`   | The user swiped against `Card.isCorrect`.                            |

`enum Answer { right, wrong }`. A snap-back release is **not** an
`Answer` — it produces no history entry and does not change the streak.

### SessionState (immutable value object)

The single piece of state shared between the two screens, owned by the
`Session` notifier.

| Field            | Type             | Notes                                                                                     |
|------------------|------------------|-------------------------------------------------------------------------------------------|
| `deck`           | `List<Card>`     | Remaining cards, top of stack at `deck.first`. `List.unmodifiable`.                       |
| `history`        | `List<Answer>`   | Ordered list of resolved answers since session start. `List.unmodifiable`.                |
| `currentStreak`  | `int`            | Count of consecutive `Answer.right` at the tail of `history`. Resets to 0 on any `wrong`. |
| `bestStreak`     | `int`            | Maximum value `currentStreak` has reached this session. Monotonic non-decreasing.         |

Derived getters (computed, no stored field):

- `correctCount`: `history.where((a) => a == Answer.right).length`
- `wrongCount`:   `history.where((a) => a == Answer.wrong).length`
- `accuracy`:     `history.isEmpty ? null : correctCount / history.length`
  — returns `null` to drive the zero-state UI (no `NaN%`).
- `isExhausted`:  `deck.isEmpty`

#### Invariants (enforced by `Session` notifier, checked by unit tests)

- `correctCount + wrongCount == history.length`
- `bestStreak >= currentStreak`
- `currentStreak` equals the length of the longest `Answer.right` run
  at the tail of `history` (0 if `history` is empty or ends in `wrong`).
- `deck` only shrinks via `answer(...)` until empty, or is replaced
  wholesale by `restart()`.
- After `restart()`, `history` is empty and both streak fields are 0.

### State transitions

```
initial state (from Session.build())
    │   deck = repo.initialDeck() shuffled, history = [], streaks = 0
    ▼
┌────────────────┐    answer(right swipe), pair correct OR
│  card on top   │    answer(left  swipe), pair wrong         ─▶ Answer.right
│                │       → streak++, best = max(best, streak), drop top
│                │
│                │    answer(right swipe), pair wrong  OR
│                │    answer(left  swipe), pair correct       ─▶ Answer.wrong
│                │       → streak = 0, drop top
│                │
│                │    snapBack — UI-only animation, NO state change
└────────────────┘
    │ (last card resolved → deck.isEmpty)
    ▼
┌────────────────┐    restart()              (back to initial)
│   exhausted    │  ──────────────────────▶
└────────────────┘
```

`snapBack` is deliberately NOT a state transition — it is a UI-level
animation that never touches `SessionState`. This is what guarantees it
can't accidentally double-count or skip cards.

## Repository boundary

### CardsRepository (abstract, domain)

`lib/features/language_cards/domain/repositories/cards_repository.dart`

```dart
abstract class CardsRepository {
  /// Returns a freshly generated, fully shuffled deck for a new
  /// session. Each invocation MUST return ≥20 cards, MUST include at
  /// least one `isCorrect: true` and one `isCorrect: false`, and MAY
  /// return a different deck on each call.
  List<Card> initialDeck();
}
```

The minimum surface needed by `Session.build()` and `Session.restart()`.
Synchronous (no `Future`) — generation is in-memory, no I/O. Returning
a fresh deck per call (instead of a stable list) is what makes the
"new session feels different" property of [research.md R7](research.md#r7-sample-data-delivery--generative-deck-from-a-vocabulary).

### CardsDataRepository (concrete, data)

`lib/features/language_cards/data/repositories/cards_data_repository.dart`

Implements `CardsRepository`. Constructor accepts an optional
`Random? random` (defaults to `Random()`). The injected `Random` is the
only source of non-determinism in this class — passing
`Random(seed)` in tests makes the generator fully reproducible.

`initialDeck()` algorithm (full spec lives in
[tasks.md T013](tasks.md#phase-2-foundational-blocking-prerequisites)):

1. Build index list `[0..vocab.length)` and shuffle it.
2. Mark the first `vocab.length ~/ 2` indices as "wrong-flipped".
3. For each vocab entry:
   - if marked wrong → emit `Card(foreign, pickedWrongTranslation, isCorrect: false)`, where `pickedWrongTranslation` is sampled uniformly from `{all vocab translations} \ {this entry's correct translation}`;
   - otherwise → emit `Card(foreign, correctTranslation, isCorrect: true)`.
4. Shuffle the resulting list so wrong/correct cards interleave.

This guarantees:
- Both `isCorrect: true` and `isCorrect: false` always appear (~half each).
- No card with `isCorrect: false` accidentally forms a real vocabulary pair (because the wrong-translation pool excludes the card's own correct translation).
- Different sessions show different decks, both in composition (which words are flipped) and order.

### FakeCardsRepository (test only)

Lives in `test/`, takes a `List<Card>` in its constructor, returns it
**verbatim** from `initialDeck()` — no generation, no shuffle. Tests
of the `Session` notifier need a known deck to assert against, so the
fake bypasses generation. Used via
`cardsRepositoryProvider.overrideWithValue(FakeCardsRepository([...]))`
in `ProviderContainer.overrides` per [[Unit Testing Guide]].

Generation invariants (true vs. wrong balance, no accidental real
pairs, determinism under fixed seed) are tested separately against the
real `CardsDataRepository` in
[tasks.md T052](tasks.md#phase-2-foundational-blocking-prerequisites).

## Wire to functional requirements

| FR     | Backed by                                                                                |
|--------|------------------------------------------------------------------------------------------|
| FR-001 | `deck.first` rendered as the visible top card on `CardsPage`.                            |
| FR-002 | `vocabulary.dart` const list (≥24 correct pairs) + `CardsDataRepository.initialDeck()` generation algorithm. Each invocation produces ≥20 mixed cards. |
| FR-003 | UI threshold check inside `SwipeableCard` before calling `Session.answer(...)`.          |
| FR-004 | `Session.answer({direction})` compares against `state.deck.first.isCorrect`.             |
| FR-005 | `state.currentStreak`, watched via `ref.watch(sessionProvider).currentStreak`.           |
| FR-006 | UI-level exit animation inside `SwipeableCard`, then the notifier advances the deck.     |
| FR-007 | UI-level snap-back animation; no state mutation.                                         |
| FR-008 | `state.isExhausted` drives the `EmptyState` widget + "начать заново" CTA → `restart()`.  |
| FR-009 | go_router `StatefulShellRoute.indexedStack`; both pages share `sessionProvider`.         |
| FR-010 | `currentStreak`, `bestStreak`, `correctCount`, `wrongCount`, `accuracy` getters.         |
| FR-011 | `history` + `accuracy` feed the accuracy gauge + last-10 ✓/✗ row.                        |
| FR-012 | `ProviderScope` lives at app root; recreated only on process restart.                    |
| FR-013 | `accuracy` returns `null` when `history.isEmpty`; UI maps to `"—"`.                      |
