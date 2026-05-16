# Phase 0 Research — Language Cards

Each entry below resolves one technical decision needed to start
implementation. All "what to do" decisions are made here; the "why" is
mirrored into `README.md` per Constitution Principle I.

The stack itself is fixed by the in-vault Flutter conventions
([[Flutter Rules]], [[Clean Architecture]], [[Common CodeStyle]],
[[Unit Testing Guide]]) — these notes are treated as *hard constraints*
on this project, so most R-entries below describe how the constraint is
applied here, not whether to apply it.

There were no `NEEDS CLARIFICATION` markers in [spec.md](spec.md), so
Phase 0 research is limited to applying the codestyle and resolving
technology questions the spec deliberately delegated to the implementer.

---

## R1. State management — Riverpod with code generation

**Decision**: `flutter_riverpod` + `riverpod_annotation` with code
generation (`@riverpod` class). A single notifier
`Session extends _$Session` in
`lib/features/language_cards/di/session_providers.dart` owns the
`SessionState`. Mutations are exposed as public methods (`answer`,
`restart`); external code never writes `state` directly. A second
generated provider `cardsRepositoryProvider` exposes the
`CardsRepository`.

**Rationale**: [[Flutter Rules]] mandates Riverpod with codegen and
forbids parallel state libraries or hand-written `Provider` /
`StateNotifier` wiring for new code. Codegen gives type-safe
`ref.read/watch`, auto-`AsyncValue` for any future async work, and
keeps the project consistent with the rest of the org's codebases.

**Alternatives considered**:
- Hand-written `StateNotifierProvider`: forbidden by [[Flutter Rules]]
  for new code; would also force renaming for consistency later.
- `provider` / `flutter_bloc` / `signals`: explicitly forbidden as
  parallel state libraries.

**Implementation notes**:
- File ends with `part 'session_providers.g.dart';`.
- After editing `@riverpod` annotations: run
  `fvm dart run build_runner build --delete-conflicting-outputs`.
- Initial state is computed inside `build()`, reading the deck from
  `ref.read(cardsRepositoryProvider).initialDeck()`.

---

## R2. Card-swipe physics — custom

**Decision**: custom implementation using `GestureDetector.onPan*` +
`AnimationController` for both the snap-back tween and the off-screen
exit tween. No `flutter_card_swiper`, no `Dismissible`.

**Rationale**: the assignment explicitly grades on "working swipe with
physics (snap-back when released early)". A package would hide the
mechanic the reviewer wants to see. Implementing it directly:
(a) demonstrates Flutter gesture/animation skill,
(b) gives precise control over rotation curve, tint, threshold, and
exit velocity,
(c) gives a strong "non-trivial decision" story for the Loom.

**Threshold for commit**: distance > 25% of card width OR pan-end
velocity > 800 px/s in the direction of motion. Below either → snap
back to rest with a 300 ms `Curves.easeOutBack` tween. Above → exit
along the direction of motion over 250 ms with `Curves.easeIn`,
off-screen travel = card-width × 1.5.

**Rotation**: `rotation = (dragDx / cardWidth) * 0.25 rad` (max ±~14°).

**Color tint overlay**: `Opacity(opacity = min(|dragDx|/threshold, 1.0))`,
green when right, red when left. Implemented as a `ColoredBox` inside
the same `Stack` as the card content.

The thresholds and durations are extracted into named constants in
`swipeable_card.dart` per [[Common CodeStyle]] ("no magic numbers").

**Card-to-card transition during exit**: when the user commits a swipe,
the *outgoing* card animates off-screen over 250 ms while the
*incoming* card (previously in the peek slot behind, at `scale 0.95` +
`Offset(0, +8)`) animates simultaneously to the top slot
(`scale 1.0` + `Offset.zero`) over the same 250 ms. Driven by a single
`AnimationController` inside `CardStack` (see plan.md / T042) so the
two motions stay locked. `CardStack` retains a snapshot of the outgoing
card for the duration so the exit visual never pops. This closes the
"what happens between cards?" gap flagged by `/speckit-analyze`.

**Alternatives considered**:
- `flutter_card_swiper` package: convenient, but opaque; customisations
  fight the API.
- `Dismissible`: built-in but designed for list items; no rotation,
  awkward snap-back, rigid exit direction.
- Letting the new card "appear" instantly after exit completes (no
  incoming animation): cheaper but feels janky on every card.

---

## R3. Haptic feedback

**Decision**: built-in `HapticFeedback` from `package:flutter/services.dart`,
with a **two-tap pattern** for the wrong answer to make the negative
signal feel distinctly different from the positive one.

- Correct answer: a single `HapticFeedback.lightImpact()` — short,
  clean, satisfying click.
- Wrong answer: TWO `HapticFeedback.heavyImpact()` calls separated by
  ~80 ms — universally-recognised "no-no" / "uh-uh" pattern, fired
  via `unawaited(_hapticWrong())`.
- Snap-back: no haptic.

**Rationale**: an earlier version used `lightImpact` vs `mediumImpact`
to differentiate, but on most Android devices these two intensities
map to nearly identical underlying haptic effects (`EFFECT_CLICK` in
both cases) and feel indistinguishable in practice. The double-thud
on wrong is creative AND universally readable: a *count* difference
(one tap vs two) survives even on devices where amplitude differences
are weak.

The side effect is triggered from `ref.listen(sessionProvider, ...)` at
the cards-page level rather than from inside the notifier itself —
keeps the notifier framework-free (`flutter/services` is a Flutter import).

**Alternatives considered**: `vibration` package — overkill, asks for
Android permissions we don't need.

---

## R4. Animation primitives

**Decision**: built-in `AnimationController` + `TweenAnimationBuilder`
for the streak counter and progress numbers. `AnimatedSwitcher`
(200 ms fade) wraps the body of `CardsPage` and handles the
deck-has-cards ↔ empty-state transition in **both** directions
(deck exhausted → fade to empty; "начать заново" → fade back to the
first card of the new deck).

**Rationale**: the animations needed are simple (number → number,
position → position, opacity → opacity). Flutter primitives cover them
without extra packages. The "animated streak" UX detail becomes a
6-line `TweenAnimationBuilder<int>` wrapping a `Text`. Using
`AnimatedSwitcher` symmetrically (rather than only on the deck-exhaust
side, as initially considered) closes the "restart transition" gap
flagged by `/speckit-analyze` for free — same widget, both directions.

**Alternatives considered**: `animations` package (Material motion) —
adds nothing for this scope; `rive` / Lottie — wildly overkill.
One-direction `AnimatedSwitcher` (only deck → empty, instant on
restart): rejected; an instant pop on restart breaks the "every
reachable state has deliberate UI" principle.

---

## R5. Navigation — go_router with StatefulShellRoute

**Decision**: `go_router` configured in `lib/core/router/app_router.dart`
via the codegen `@riverpod` provider `appRouterProvider`. The two-tab
shell uses `StatefulShellRoute.indexedStack` so each tab's widget state
survives switching tabs. Bottom-nav is built inside the shell builder.

```text
/
└── ShellRoute (StatefulShellRoute.indexedStack)
    ├── branch[0]  /cards          → CardsPage
    └── branch[1]  /progress       → ProgressPage
```

**Rationale**: [[Flutter Rules]] mandates go_router and forbids
parallel navigators. `StatefulShellRoute.indexedStack` is the
canonical go_router pattern for bottom-nav with per-tab state retention
— it gives us the same "both screens stay alive across nav" property
that a hand-rolled `IndexedStack` would, while keeping route definitions
declarative and `BuildContext`-free at the notifier layer.

**Implementation note**: the notifier never needs to navigate (the
session is shared via Riverpod; tab switching is a pure UI action).
If a notifier ever needed to push, it would call
`ref.read(appRouterProvider).go(path)` — never accept a
`BuildContext` ([[Flutter Rules]]).

**Alternatives considered**:
- Plain `BottomNavigationBar` + `IndexedStack`: forbidden as a
  parallel navigator.
- AppBar action + `Navigator.push`: same — and less polished UX than
  bottom-nav.
- `PageView`: gestural tab-switch would collide with card-swipe.

---

## R6. Progress-screen visualization (FR-011)

**Decision**: a circular accuracy gauge implemented with a custom
`CustomPainter` (arc proportional to accuracy %, percentage label
centered) plus a horizontal row of the last 10 answers as ✓/✗ icons.

**Rationale**: the gauge satisfies "any visualization, your choice"
from the assignment; the recent-answers row is the explicit UX bonus
("История последних 10 ответов"). Both are cheap, both are visually
load-bearing, both demonstrate Flutter skill.

**Alternatives considered**:
- Linear progress bar: too plain for a feature screen.
- `fl_chart` / `pie_chart` package: more polish than needed; the custom
  painter is ~30 lines and is a stronger demo.

---

## R7. Sample-data delivery — generative deck from a vocabulary

**Decision**: the data layer holds a **vocabulary** of correct
`(foreign, translation)` pairs as a const list in
`lib/features/language_cards/data/datasources/vocabulary.dart` (≥24
entries, including the four assignment examples plus `Table → стол`
and `Tree → дерево` so the assignment's illustrative wrong pairs
`Ball → стол` and `Chair → дерево` can emerge from generation). The
`Card` deck itself is **not** stored anywhere — it is generated per
session by `CardsDataRepository.initialDeck()`:

1. shuffle vocabulary indices;
2. mark the first half of the shuffled indices as "wrong-flipped"
   (guarantees both classes appear);
3. for each vocab entry: keep its correct translation, or replace it
   with a uniform-random translation drawn from
   `{all vocab translations} \ {own correct translation}` (so wrong
   cards never form an accidentally real pair);
4. shuffle the resulting list so wrong/correct cards interleave.

`Random` is injected via the repository constructor (default
`Random()`; tests pass `Random(seed)` for determinism).

**Rationale**: a static hardcoded list with `Ball → стол` baked in as
*always wrong* means after two playthroughs the learner is recognising
**pairs**, not **translations**. The generative approach gives every
session different wrong cards, drawn from the same pool of real
translations — so the learner is forced to actually evaluate the
translation each time. This is a noticeably stronger story for the
Loom narration than "I shuffled 24 hardcoded cards", and it costs
~25 lines of code in the repository.

**Generation invariants** (verified by `cards_data_repository_test.dart`
per [[Unit Testing Guide]]):
- Deck length ≥ 20 (≥ vocabulary size in practice).
- At least one card with each `isCorrect` value.
- For every `isCorrect: false` card, its `(foreign, translation)` pair
  is NOT a real pair in the vocabulary (no false negatives).
- For every `isCorrect: true` card, its `(foreign, translation)` pair
  is a real pair in the vocabulary.
- Fixed seed → identical deck (determinism for tests).
- Different seeds → different decks (variety for users).

**Alternatives considered**:

- **Hardcoded const list of `Card`s (original approach)**: simpler
  (≤5 lines per card, no algorithm). Rejected because every wrong
  pair is fixed across sessions, weakening the learning signal and
  the demo. The assignment explicitly permits hardcoded data, so this
  alternative is valid but uninspired; we're spending the extra ~25
  lines for a stronger product story.

- **Inlined const list in the widget**: violates the [[Clean
  Architecture]] dependency rule and forces tests to bypass DI.
  Rejected regardless of generation approach.

- **Asset JSON file**: adds a parsing path with no upside for a const
  vocabulary.

- **Generation with replacement** (vocabulary smaller than deck, same
  foreign word can appear twice — once correct, once wrong):
  considered for variety, rejected because seeing
  `Doll → кукла (correct)` and then `Doll → стол (wrong)` in the
  same session is confusing UX. Without-replacement (one card per
  vocabulary entry per session) is cleaner.

---

## R8. "Начать заново" restart semantics

**Decision**: tapping "начать заново" produces a fresh `SessionState`
(deck reshuffled via the repository, history cleared, current and best
streak reset to 0). The progress screen consequently shows the
zero-state until the first answer of the new session.

**Rationale**: "лучший стрик за сессию" in the spec implies the best
streak is per-session, and the "начать заново" affordance clearly
delimits a session boundary. Carrying best streak across the restart
would conflict with this wording.

**Alternatives considered**: keep best streak across restarts within
the same app run — surprising given the spec wording.

---

## R9. Testing scope and pattern

**Decision**: unit tests for the `Session` notifier only, under
`test/features/language_cards/di/session_test.dart`. Pattern follows
[[Unit Testing Guide]]:

```dart
test('streak resets on wrong answer', () async {
  final container = ProviderContainer(
    overrides: [
      cardsRepositoryProvider.overrideWithValue(
        FakeCardsRepository([
          const Card('A', 'tr', isCorrect: true),
          const Card('B', 'tr', isCorrect: false),
        ]),
      ),
    ],
  );
  addTearDown(container.dispose);

  final notifier = container.read(sessionProvider.notifier);
  notifier.answer(direction: SwipeDirection.right); // A: claim correct → right → streak=1
  notifier.answer(direction: SwipeDirection.right); // B: claim correct → wrong → streak=0

  expect(container.read(sessionProvider).currentStreak, 0);
  expect(container.read(sessionProvider).bestStreak, 1);
});
```

Cases covered:
- Streak increments on right answer; resets on wrong answer.
- `bestStreak` is monotonic non-decreasing within a session.
- `correctCount + wrongCount == history.length`.
- `accuracy` returns `null` when `history.isEmpty` (drives zero-state UI).
- `restart()` clears history and streaks; new deck is the
  `initialDeck()` shuffled.
- Calling `answer()` when `isExhausted` is treated as a bug (asserts
  in debug; behavior in release documented but not exercised).

Widget / Patrol integration tests are explicitly out of scope for the
time budget — documented in README under "что бы улучшил при большем
времени".

**Rationale**: [[Unit Testing Guide]] says "many small unit tests for
new logic, integration tests reserved for critical journeys". For this
size, all the bug-prone logic lives in the notifier; the UI is
verifiable by eye in the Loom. A focused notifier test suite catches
the regression class that matters most without spending most of the
budget on harness ceremony.

**Commands**: `fvm flutter test` (whole suite),
`fvm flutter test test/features/language_cards/di/session_test.dart`
(single file).

---

## R10. Project layout — feature-based Clean Architecture

**Decision**: one feature `features/language_cards` with the standard
[[Clean Architecture]] subfolders (`di/`, `domain/{entities,repositories}/`,
`data/{datasources,repositories}/`, `presentation/{cards,progress}/`).
Router shell lives in `core/router/`. Tests under `test/` mirror `lib/`.

**Rationale**: the codestyle is feature-based. Two presentation
surfaces (cards and progress) that share one domain model are still
*one* feature; splitting into two would force shared-state across
feature trees, which the codestyle explicitly avoids ("prefer
communicating across features via shared domain abstractions").

**Trade-off acknowledged**: `di/`, `domain/`, `data/`, `presentation/`
all materially exist even though `data/` holds only a const list. This
is the codestyle's stance — kept here for consistency with the rest of
the org. README will frame this as deliberate.

**Layer rules** (enforced by import discipline, checked by linter):
- `domain/` imports nothing from `data/`, `presentation/`, or
  `package:flutter/*`.
- `data/` implements `domain/repositories/` contracts; depends only on
  `domain/`.
- `presentation/` depends on `domain/`; reads providers from `di/`.
- `di/` wires `domain/` interfaces to `data/` implementations.

---

## R11. FVM + code-generation workflow

**Decision**: all Flutter/Dart CLI invocations go through FVM
(`fvm flutter …`, `fvm dart …`). Any change to `@riverpod` providers
or `part 'foo.g.dart'` directives is followed by:

```bash
fvm dart run build_runner build --delete-conflicting-outputs
```

For active iteration:

```bash
fvm dart run build_runner watch --delete-conflicting-outputs
```

`.fvmrc` pins the Flutter version for this repo. CI / reviewer machines
that don't have FVM can still run `flutter …` directly — FVM only
ensures local pinning matches the org default.

**Rationale**: per [[Flutter Rules]]. Reviewers who follow the project
README will use FVM by default; deviations require an explicit note.

**Implementation note**: `pubspec.yaml` SDK constraint is `^3.7.0`
matching [[Flutter Rules]]. Concrete pinned SDK comes from the FVM
config on the dev machine.

---

## R13. Tab activation — re-trigger Progress count-up on re-entry

**Decision**: expose a Riverpod codegen notifier
`@riverpod class ProgressVisitCount extends _$ProgressVisitCount` in
`lib/core/router/app_router.dart` next to the router. The shell
builder's bottom-nav `onTap` increments it via `recordVisit()` only
when the destination is the Progress tab AND the current branch is
not already Progress (so re-taps of the active tab do nothing). The
`ProgressPage` reads `final visit = ref.watch(progressVisitCountProvider);`
and uses `ValueKey('current-streak-$visit')` etc. on each
`TweenAnimationBuilder<int>` numeric widget — changing the key forces
the builder to re-mount and animate from `0 → currentValue` again.

**Rationale**: with `StatefulShellRoute.indexedStack`, the Progress
tab's widget tree is kept alive across tab switches. Without a
re-trigger, `TweenAnimationBuilder` only animates on its initial
mount, so subsequent visits would render the final values instantly —
breaking the "counter roll-up при появлении экрана" UX detail from
the spec. Keying by visit count is the smallest change that turns
this back on without throwing away the keep-alive state.

**Alternatives considered**:
- `RouteAware` mixin: works with `Navigator` but not naturally with
  go_router's shell routes; verbose.
- Recreating the page tree on each visit (e.g. wrapping the branch in
  `KeyedSubtree` with a fresh key): loses every other piece of widget
  state (scroll position, etc.) — bigger hammer than the problem.
- `WidgetsBindingObserver` lifecycle hooks: tab switches don't fire
  lifecycle callbacks; would not trigger.

This closes the "re-entry doesn't re-animate" gap flagged by
`/speckit-analyze`.

---

## R14. First-card animated swipe preview

**Decision**: instead of a static affordance (chevrons, labels, etc.),
the very first card of a new session auto-demos the swipe gesture: it
slides right (~20% width, green tint, slight rotation), snaps back,
slides left (~20% width, red tint, opposite rotation), snaps back —
then waits for the user. The preview drives the *same* `dragDx` value
that real user dragging writes, so it visually reuses the rotation
(T035) and color-tint (T036) logic without duplication. The card
literally looks like it's being swiped by an invisible hand.

**Timing** (named constants in `swipeable_card.dart`, no magic
numbers per [[Common CodeStyle]]):
- 400 ms pre-pause (let the user register that there's a card)
- 350 ms slide right + 250 ms snap-back
- 350 ms slide left  + 250 ms snap-back
- Total ≈ 1.6 s.

**Activation**: runs only when the card is mounted AND
`ref.watch(sessionProvider).history.isEmpty`. The check is naturally
true again after `restart()`, so the preview re-runs on the first
card of every fresh session — but never repeats within a session.

**Cancellation**: a `Listener(onPointerDown: ...)` wrapping the card
stops the preview controller the moment the user touches the card,
snaps `dragDx` back to 0 over 100 ms, and hands control to the normal
`GestureDetector`. The preview never resumes for the same card
instance.

**Safety**: 20% offset is well below the 25% commit threshold
(T025), so the preview cannot programmatically commit a swipe.
Additionally, the SwipeableCard's commit logic is guarded by a
`previewActive` flag.

**Rationale**: a static chevron hint shows *where* but not *how* —
a reviewer who has never used the app could still mis-interpret it
as a button. An animated preview demonstrates the exact gesture the
app expects, in the language of the medium. This is the single
biggest "deliberate UX for an unspecified state" lever in the
project (Constitution Principle II), and it costs ~30 lines.

**Alternatives considered**:
- Static chevrons + tint overlay: cheaper but ambiguous (button vs.
  swipe target).
- A ghost-hand SVG / Lottie animation: more visually polished, but
  needs an asset, and would diverge from "no extra animation
  packages" decision in R4.
- Tutorial dialog on first launch: invasive; adds another modal state
  to manage and breaks immediacy.

This closes the "first-launch user does not know to swipe" gap
flagged by `/speckit-analyze`.

---

## R16. Motivational message on Progress

**Decision**: a short Russian-language message appears under the
accuracy gauge on `ProgressPage`, chosen by a pure function
`String? motivationFor(double? accuracy)` that lives in
`lib/features/language_cards/presentation/progress/motivation.dart`
(presentation layer per [[Flutter Rules]] — strings stay out of
`domain/`).

**Buckets** (boundaries are tunable; final wording is the
implementer's call — committed to git in `motivation.dart`):

| `accuracy` | Message (example) |
|---|---|
| `null` | `null` — nothing shown (zero-state) |
| `[0.0, 0.30)` | «Не сдавайся, продолжай!» |
| `[0.30, 0.60)` | «Хороший старт, идёшь в нужную сторону» |
| `[0.60, 0.80)` | «Уверенный прогресс!» |
| `[0.80, 0.95)` | «Отлично идёшь, держи темп» |
| `[0.95, 1.0]` | «Мастер слов» |

The function is **pure** — same input → same output, no
randomness — so the spec's "same accuracy always yields the same
message" guarantee holds trivially.

**Placement**: directly below the accuracy gauge, above the
recent-answers row, in a fixed-height slot so the page layout doesn't
jump when the message changes between bucket boundaries.

**Transition**: wrap the message `Text` in an `AnimatedSwitcher`
(`duration: 250ms`, `transitionBuilder: FadeTransition`) keyed by the
message string itself — so crossing a bucket boundary fades the old
message out and the new one in, matching the count-up feel of the
numbers above. Optional but cheap.

**Testing**: trivial table-driven unit tests against
`motivationFor` — every bucket boundary, plus `null` input — placed
in `test/features/language_cards/presentation/progress/motivation_test.dart`
if added. For test-budget reasons, *implementer's call* whether to
add the test file: a 6-line `switch`-on-`double` doesn't strongly
demand a test, but adding one is ~10 minutes and demonstrates pure-
function testing pattern.

**Rationale**: the ТЗ lists "мотивационное сообщение в зависимости от
точности" under "UX-details приветствуются" — explicitly welcomed.
Cost is ~20 lines (function + widget + import); upside is a small
delight moment on each Progress visit and a clearly-correct read on
the spec checklist.

**Alternatives considered**:
- Dynamic LLM-generated messages: massively over-engineered for this
  scope, introduces dependencies, breaks determinism.
- Streak-based message ("серия 5 подряд!") rather than accuracy-based:
  the ТЗ says "в зависимости от точности" specifically, so we follow
  that signal.
- Single static message ("отличная работа!"): defeats the
  "в зависимости от точности" requirement.

---

## R17. Linter

**Decision**: `analysis_options.yaml` includes
`package:flutter_lints/flutter.yaml` and turns on:
- `prefer_single_quotes`
- `unawaited_futures`

Per [[Common CodeStyle]] / [[Flutter Rules]]. Generated files
(`*.g.dart`) are excluded from manual style review.

**Verification**: `fvm flutter analyze` is run before declaring the
task done (Quality gates rule from [[Common CodeStyle]]).
