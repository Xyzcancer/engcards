---

description: "Task list for Language Cards implementation"
---

# Tasks: Language Cards

**Input**: Design documents from `specs/001-language-cards/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/session-state.md](contracts/session-state.md), [quickstart.md](quickstart.md)

**Tests**: Unit tests for the `Session` notifier are in scope per
[[Unit Testing Guide]] and `research.md` R9 (`ProviderContainer` + a
`FakeCardsRepository`). Widget / Patrol integration tests are out of
scope; their omission is documented in README.

**Organization**: tasks are grouped by user story. Each story is a
complete, independently testable increment. MVP = Phases 1 + 2 + 3.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependencies on incomplete tasks).
- **[Story]**: which user story this task belongs to (US1, US2, US3).
- Every task includes the exact file path.

## Path conventions

Single Flutter mobile project, feature-based Clean Architecture per
[plan.md](plan.md):

- App: `lib/`, `test/` at repository root.
- One feature: `lib/features/language_cards/{di,domain,data,presentation}/`.
- Cross-cutting: `lib/core/router/`.
- Tooling: **all CLI through FVM** (`fvm flutter …`, `fvm dart …`).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: project initialization, tooling, dependencies, and the
empty directory skeleton.

- [ ] T001 Initialize Flutter project at repo root: `fvm flutter create --org com.example --project-name eng_cards_test_project .` (skip if `lib/main.dart` already exists; otherwise it generates the standard scaffold inside the existing repo)
- [ ] T002 Pin Flutter SDK via FVM: create `.fvmrc` with the chosen stable version (run `fvm use <version>` once locally), and verify `pubspec.yaml` `sdk:` constraint is `^3.7.0`
- [ ] T003 [P] Add runtime deps to [pubspec.yaml](../../pubspec.yaml): `flutter_riverpod`, `riverpod_annotation`, `go_router`
- [ ] T004 [P] Add dev deps to [pubspec.yaml](../../pubspec.yaml): `build_runner`, `riverpod_generator`, `custom_lint`, `riverpod_lint`, `flutter_lints`
- [ ] T005 [P] Configure [analysis_options.yaml](../../analysis_options.yaml) to include `package:flutter_lints/flutter.yaml` and enable `prefer_single_quotes` + `unawaited_futures`; exclude `**/*.g.dart` from manual style
- [ ] T006 Run `fvm flutter pub get` to install dependencies
- [ ] T007 [P] Create empty directory skeleton: `lib/core/router/`, `lib/features/language_cards/{di,domain/entities,domain/repositories,data/datasources,data/repositories,presentation/cards/widgets,presentation/progress/widgets}/`, `test/features/language_cards/{di,data}/`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: domain entities, repository boundary, DI wiring, and the
go_router shell — everything that every user story depends on.

**⚠️ CRITICAL**: no user-story work can begin until this phase is complete.

- [ ] T008 [P] Create `Card` entity in [lib/features/language_cards/domain/entities/card.dart](../../lib/features/language_cards/domain/entities/card.dart) — fields `foreign`, `translation`, `isCorrect`, const constructor, `==`/`hashCode`/`toString`
- [ ] T009 [P] Create `Answer` enum in [lib/features/language_cards/domain/entities/answer.dart](../../lib/features/language_cards/domain/entities/answer.dart) — variants `right`, `wrong`
- [ ] T010 [P] Create `SessionState` immutable value in [lib/features/language_cards/domain/entities/session_state.dart](../../lib/features/language_cards/domain/entities/session_state.dart) — fields per [data-model.md](data-model.md), `List.unmodifiable` wrappers, `SessionState.initial(List<Card> deck)` named ctor, `copyWith`, derived getters `correctCount`/`wrongCount`/`accuracy`/`isExhausted`, asserted invariants (`bestStreak >= currentStreak`)
- [ ] T011 [P] Create abstract `CardsRepository` in [lib/features/language_cards/domain/repositories/cards_repository.dart](../../lib/features/language_cards/domain/repositories/cards_repository.dart) — single method `List<Card> initialDeck()`. Contract: returns a freshly-generated, fully-shuffled deck of `Card`s for a new session; ≥20 entries; contains both `isCorrect: true` and `isCorrect: false`; repeated calls return different decks (different "wrong" picks + different order). Generation policy is implementation-internal.
- [ ] T012 [P] Create vocabulary list in [lib/features/language_cards/data/datasources/vocabulary.dart](../../lib/features/language_cards/data/datasources/vocabulary.dart) — `const List<(String foreign, String translation)>` of **only correct** pairs, ≥24 entries so a session has enough material without sampling-with-replacement. MUST include all four examples from the assignment as correct pairs: `('Doll', 'кукла')`, `('Ball', 'мяч')`, `('Window', 'окно')`, `('Chair', 'стул')`. SHOULD include `('Table', 'стол')` and `('Tree', 'дерево')` so the assignment's illustrative wrong pairs (`Ball → стол`, `Chair → дерево`) emerge naturally when the generator picks them. No card-level "isCorrect" field here — this file holds *truth*, not deck composition.
- [ ] T013 Create `CardsDataRepository implements CardsRepository` in [lib/features/language_cards/data/repositories/cards_data_repository.dart](../../lib/features/language_cards/data/repositories/cards_data_repository.dart) — constructor accepts an optional `Random? random` (defaults to `Random()`; tests inject seeded `Random(42)` for determinism). `initialDeck()` algorithm: (1) build index list `[0..vocab.length)` and shuffle with `_random`; (2) mark the first `vocab.length ~/ 2` indices as "wrong-flipped" (guarantees both classes represented); (3) for each vocab entry: if its index is in the wrong-flipped set, pick a random translation from `{all vocab translations} \ {this entry's correct translation}` and emit `Card(foreign, pickedWrongTranslation, isCorrect: false)`; otherwise emit `Card(foreign, correctTranslation, isCorrect: true)`; (4) shuffle the resulting list with `_random` so wrong/correct cards are interleaved in viewing order; return. Each invariant verified by tests in T052. Named constants for `wrongShareDenominator = 2` etc. per [[Common CodeStyle]]. (depends on T008, T011, T012)
- [ ] T014 Create `@riverpod CardsRepository cardsRepository(Ref ref) => CardsDataRepository();` in [lib/features/language_cards/di/cards_repository_provider.dart](../../lib/features/language_cards/di/cards_repository_provider.dart) with `part 'cards_repository_provider.g.dart'` (depends on T011, T013)
- [ ] T015 Create router skeleton in [lib/core/router/app_router.dart](../../lib/core/router/app_router.dart): `@riverpod GoRouter appRouter(Ref ref)` returning a `GoRouter` whose root is a `StatefulShellRoute.indexedStack` with two branches (`/cards` placeholder, `/progress` placeholder); initial branch index = 0 (Cards); shell builder renders a `Scaffold` with `BottomNavigationBar` switching `navigationShell.goBranch(index)`; in the same file expose `@riverpod class ProgressVisitCount extends _$ProgressVisitCount { @override int build() => 0; void recordVisit() => state++; }` — incremented from the bottom-nav `onTap` only when `i == 1 && navigationShell.currentIndex != 1` (so it counts true entries to Progress, not re-taps of the active tab); `part 'app_router.g.dart'`
- [ ] T016 Create [lib/app.dart](../../lib/app.dart) — `App` widget: `ConsumerWidget`, returns `MaterialApp.router(routerConfig: ref.watch(appRouterProvider), theme: ...)`
- [ ] T017 Replace [lib/main.dart](../../lib/main.dart) with `void main() => runApp(const ProviderScope(child: App()));`
- [ ] T018 Run `fvm dart run build_runner build --delete-conflicting-outputs` to produce `*.g.dart` for the providers from T014 and T015 (depends on T014, T015)
- [ ] T019 Smoke-run `fvm flutter run` and confirm the shell renders both empty tabs without errors (depends on T018, T016, T017)
- [ ] T052 [P] Write generation tests in [test/features/language_cards/data/cards_data_repository_test.dart](../../test/features/language_cards/data/cards_data_repository_test.dart) — construct `CardsDataRepository(random: Random(42))` for determinism; assertions: (a) `initialDeck().length == vocabulary.length` (≥20, ≥24 per T012); (b) the deck contains at least one card with `isCorrect: true` AND at least one with `isCorrect: false`; (c) for every card with `isCorrect: false`, its `translation` is NOT equal to the vocabulary's true translation for that `foreign` (no accidental real-pair matches); (d) for every card with `isCorrect: true`, its `(foreign, translation)` pair exists verbatim in the vocabulary; (e) repeated calls with two *different* `Random` seeds produce decks whose **multisets of (foreign, translation, isCorrect)** differ (probabilistic — verify with seeds 1 and 2); (f) repeated calls with the *same* seed produce identical decks (determinism). Each behavior in its own `group('CardsDataRepository / ...', ...)`. (depends on T011, T012, T013)

**Checkpoint**: foundation ready — every user story can now begin. Generation invariants are verified before any story consumes the deck.

---

## Phase 3: User Story 1 — Learn words by swiping cards (Priority: P1) 🎯 MVP

**Goal**: a working card-screen loop. The learner sees a card, drags
it, gets snap-back below threshold or commit above; the streak
increments on right answers and resets on wrong ones; when the deck is
exhausted, an empty state with "начать заново" appears.

**Independent Test** (per spec User Story 1): complete the full deck
(≥20 cards) using a mix of right/left swipes; verify every card
resolves once, snap-back works, streak math is correct, and the empty
state with restart CTA appears at the end.

### Tests for User Story 1

Per [[Unit Testing Guide]] — `ProviderContainer` + `addTearDown`
+ `FakeCardsRepository`. Write tests before implementation; they will
fail until T021 lands.

- [ ] T020 [P] [US1] Create `FakeCardsRepository` test helper (lives inside [test/features/language_cards/di/session_test.dart](../../test/features/language_cards/di/session_test.dart) or a sibling file) — constructor takes a `List<Card>`, returns it verbatim from `initialDeck()` (no generation, no shuffle — tests need a stable, known deck to assert against)
- [ ] T021 [P] [US1] Write unit tests in [test/features/language_cards/di/session_test.dart](../../test/features/language_cards/di/session_test.dart): build initial state, right-swipe-on-correct increments streak, left-swipe-on-wrong increments streak, right-swipe-on-wrong resets streak to 0, left-swipe-on-correct resets streak to 0, `bestStreak` is monotonic non-decreasing, `correctCount + wrongCount == history.length`, `accuracy` returns `null` for empty history, `restart()` produces a state equal to initial with a freshly-generated deck — each `group('Session / ...', () { ... })` per behavior. Tests inject a `FakeCardsRepository` with a known small deck so assertions are deterministic. (Generation-algorithm tests live separately in T052.)

### Implementation for User Story 1

- [ ] T022 [US1] Implement `@riverpod class Session extends _$Session` in [lib/features/language_cards/di/session_providers.dart](../../lib/features/language_cards/di/session_providers.dart): `@Riverpod(keepAlive: true)`, `build()` reads `ref.read(cardsRepositoryProvider).initialDeck()` (the repository already returns a fully-shuffled, freshly-generated deck — Session.build() does NOT shuffle again) and returns `SessionState.initial(deck)`; public `answer({required SwipeDirection direction})` and `restart()` per [contracts/session-state.md](contracts/session-state.md); `restart()` re-reads from the repository so a new generation happens; `part 'session_providers.g.dart'` (depends on T010, T011, T014; tests from T021 should now pass)
- [ ] T023 [US1] Run `fvm dart run build_runner build --delete-conflicting-outputs` to regenerate `*.g.dart` for the new `Session` notifier (depends on T022)
- [ ] T024 [US1] Define `enum SwipeDirection { left, right }` in [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart) (or a sibling `types.dart` if a second widget needs it)
- [ ] T025 [US1] Implement `SwipeableCard` in [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart) — `StatefulWidget` with `AnimationController`s for snap-back and exit; `GestureDetector(onPanUpdate, onPanEnd)`; commit threshold = `distance > 25% width OR velocity > 800 px/s`; snap-back 300 ms `Curves.easeOutBack`, exit 250 ms `Curves.easeIn` to `1.5 * width` (both within SC-002 caps of 400 ms / 1 s); named constants (no magic numbers per [[Common CodeStyle]]); calls `onCommit(SwipeDirection)` callback at the start of the exit animation so `CardStack` (T042) can run the incoming-card animation in lockstep — exit and incoming-from-peek share the same 250 ms duration; ignores rotation/tint for now (added in US3)
- [ ] T026 [US1] Implement `EmptyState` in [lib/features/language_cards/presentation/cards/widgets/empty_state.dart](../../lib/features/language_cards/presentation/cards/widgets/empty_state.dart) — centered message + `ElevatedButton('начать заново')` calling `onRestart`
- [ ] T027 [US1] Implement `CardsPage` in [lib/features/language_cards/presentation/cards/cards_page.dart](../../lib/features/language_cards/presentation/cards/cards_page.dart) — `ConsumerWidget`, reads `session = ref.watch(sessionProvider)`, top of body: streak counter `Text('Стрик: ${session.currentStreak}')`; body: wrap in `AnimatedSwitcher(duration: 200ms, child: session.isExhausted ? const EmptyState(...) : SwipeableCard(...))` so the empty-state↔cards transition fades in *both* directions (deck-exhausted AND restart); pass keys so AnimatedSwitcher can tell the children apart (`ValueKey('empty')` vs `ValueKey('cards')`); restart callback = `ref.read(sessionProvider.notifier).restart`; commit callback = `(d) => ref.read(sessionProvider.notifier).answer(direction: d)`. CardStack from T042 replaces the bare SwipeableCard in T043.
- [ ] T028 [US1] Wire `/cards` branch in [lib/core/router/app_router.dart](../../lib/core/router/app_router.dart) to render `CardsPage` (replace placeholder from T015)
- [ ] T029 [US1] Manual verification: launch app via `fvm flutter run`; complete the deck end-to-end using a mix of swipes; check the empty state and restart CTA appear at the end; covers spec US1 Acceptance Scenarios 1–5

**Checkpoint**: User Story 1 is fully functional — MVP shippable. Loom video can be recorded against this state.

---

## Phase 4: User Story 2 — See session progress (Priority: P2)

**Goal**: a second screen reachable via bottom-nav that shows current
streak, best streak, correct/wrong counts, accuracy %, and a
visualization. The same `sessionProvider` powers both screens.

**Independent Test** (per spec User Story 2): answer a known sequence
(e.g. 6 right + 4 wrong) on the Cards tab, switch to Progress, verify
all four numbers, accuracy %, and the gauge match the expected values;
revisit without further answers — values are stable.

### Implementation for User Story 2

- [ ] T030 [P] [US2] Implement `AccuracyGauge` in [lib/features/language_cards/presentation/progress/widgets/accuracy_gauge.dart](../../lib/features/language_cards/presentation/progress/widgets/accuracy_gauge.dart) — `CustomPaint` that draws a background circle stroke and an arc proportional to `accuracy ?? 0.0`; centered `Text('${(accuracy * 100).round()}%')` when non-null, else `Text('—')`; size driven by `LayoutBuilder` so it scales to its slot
- [ ] T031 [P] [US2] Implement `ProgressPage` skeleton in [lib/features/language_cards/presentation/progress/progress_page.dart](../../lib/features/language_cards/presentation/progress/progress_page.dart) — `ConsumerWidget`, reads `session = ref.watch(sessionProvider)`, renders a `Column` with: title, `AccuracyGauge(accuracy: session.accuracy)`, four `Text` rows for current streak / best streak / correct / wrong (raw values, not animated yet — animation is US3)
- [ ] T032 [US2] Zero-state handling on `ProgressPage`: if `session.history.isEmpty`, show "Сыграйте первую карточку, чтобы увидеть прогресс" subtitle; gauge shows `—` (depends on T030, T031)
- [ ] T033 [US2] Wire `/progress` branch in [lib/core/router/app_router.dart](../../lib/core/router/app_router.dart) to render `ProgressPage` (replace placeholder from T015) (depends on T031)
- [ ] T034 [US2] Manual verification: answer a known sequence on Cards, switch to Progress tab via bottom-nav, verify numbers; return to Cards and confirm top card and streak state are preserved (`StatefulShellRoute.indexedStack` keep-alive); covers spec US2 Acceptance Scenarios 1–3

**Checkpoint**: User Stories 1 and 2 both work independently. App is feature-complete; remaining tasks are polish.

---

## Phase 5: User Story 3 — UX polish surfaces (Priority: P3)

**Goal**: every "приветствуется" UX detail from the assignment is
present — rotation, tint, haptics, animated counters, recent-answers
strip. Each is independently shippable; together they make the demo
feel deliberate.

**Independent Test** (per spec User Story 3): each detail is verifiable
on its own — drag halfway and see rotation + tint; commit and feel
haptic; trigger a streak and see counter animate; open Progress and
see numbers count up + last-10 ✓/✗ row.

### Implementation for User Story 3

- [ ] T035 [P] [US3] Add card rotation during drag inside [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart): wrap the card body in `Transform.rotate(angle: (dragDx / cardWidth) * 0.25)`; named constant `_maxDragRotationFactor = 0.25` (depends on T025)
- [ ] T036 [P] [US3] Add color tint overlay in [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart): `Stack` child = `Opacity(opacity: min((dragDx.abs() / commitDistanceThreshold), 1.0), child: ColoredBox(color: dragDx >= 0 ? Colors.green : Colors.red))` (depends on T025)
- [ ] T037 [P] [US3] Add haptic feedback via `ref.listen(sessionProvider, ...)` in [lib/features/language_cards/presentation/cards/cards_page.dart](../../lib/features/language_cards/presentation/cards/cards_page.dart): compare `prev.history.length` vs `next.history.length`; on grow + last entry `Answer.right` → `HapticFeedback.lightImpact()`; otherwise `HapticFeedback.mediumImpact()` (depends on T027)
- [ ] T038 [P] [US3] Animate streak counter in [lib/features/language_cards/presentation/cards/cards_page.dart](../../lib/features/language_cards/presentation/cards/cards_page.dart): wrap the streak `Text` in `TweenAnimationBuilder<int>(duration: 250ms, tween: IntTween(begin: previousStreak, end: session.currentStreak), builder: (_, value, __) => Text('Стрик: $value'))` (depends on T027)
- [ ] T039 [P] [US3] Animate progress numbers in [lib/features/language_cards/presentation/progress/progress_page.dart](../../lib/features/language_cards/presentation/progress/progress_page.dart): wrap each numeric `Text` in `TweenAnimationBuilder<int>(duration: 400ms, tween: IntTween(begin: 0, end: value))`; key each builder with `ValueKey('current-streak-$visitCount')` etc., where `visitCount = ref.watch(progressVisitCountProvider)` (from T015) — this re-triggers the count-up roll-up every time the user re-enters the Progress tab, not just on first mount (depends on T031, T015)
- [ ] T040 [P] [US3] Implement `RecentAnswersRow` in [lib/features/language_cards/presentation/progress/widgets/recent_answers_row.dart](../../lib/features/language_cards/presentation/progress/widgets/recent_answers_row.dart): horizontal `Row` of up to 10 `Icon` widgets derived from `session.history.reversed.take(10).toList().reversed.toList()`; ✓ green for `Answer.right`, ✗ red for `Answer.wrong`; placeholder text when history is empty
- [ ] T041 [US3] Add `RecentAnswersRow` to `ProgressPage` body in [lib/features/language_cards/presentation/progress/progress_page.dart](../../lib/features/language_cards/presentation/progress/progress_page.dart) below the gauge (depends on T040, T031)
- [ ] T042 [P] [US3] Implement `CardStack` in [lib/features/language_cards/presentation/cards/widgets/card_stack.dart](../../lib/features/language_cards/presentation/cards/widgets/card_stack.dart) — `StatefulWidget` rendering up to two cards: the *top* (interactive `SwipeableCard` for `deck.first`) and the *peek* (non-interactive, behind the top, `scale 0.95`, `Offset(0, +8)` per [[Common CodeStyle]] named constants). On commit:  (a) the top card runs its 250 ms exit animation (T025); (b) **simultaneously** the peek card animates from `scale 0.95 / Offset(0, +8)` → `scale 1.0 / Offset.zero` over the same 250 ms via a single `AnimationController` driven by `CardStack`; (c) `CardStack` retains a snapshot of the outgoing top in local state for those 250 ms so the exit doesn't pop, then rebuilds against the new `deck.first` after the controller completes. Hidden entirely when `deck.length == 0` (empty state via `AnimatedSwitcher` in T027 takes over). Falls back gracefully to "top only" when `deck.length == 1` (peek slot empty) (depends on T025, T027)
- [ ] T043 [US3] Replace the bare `SwipeableCard` in [lib/features/language_cards/presentation/cards/cards_page.dart](../../lib/features/language_cards/presentation/cards/cards_page.dart) with `CardStack(deck: session.deck, onCommit: ...)` (depends on T042)
- [ ] T044 [US3] Manual verification: drag halfway → rotation + tint visible; commit → distinct haptic; streak grows → counter animates; switch to Progress → numbers count up, last-10 row shows, motivational message appears between the gauge and the recent-answers row; cross a bucket boundary by answering a few more cards and see the message fade-transition to the new bucket; switch away and back to Progress → numbers count up *again*; on the very first card of a fresh session, the card auto-demos a right-then-left swipe preview that snaps back without committing, and touching the card mid-preview cancels it cleanly; covers spec US3 Acceptance Scenarios 1–4 plus the four constitution-driven gaps from analysis
- [ ] T053 [P] [US3] Motivational message on Progress: create [lib/features/language_cards/presentation/progress/motivation.dart](../../lib/features/language_cards/presentation/progress/motivation.dart) with `String? motivationFor(double? accuracy)` — pure function returning `null` when `accuracy == null`, otherwise selecting one of five Russian strings based on the buckets `[0, 0.30) / [0.30, 0.60) / [0.60, 0.80) / [0.80, 0.95) / [0.95, 1.0]` per research.md R16; named constants for bucket boundaries per [[Common CodeStyle]]. In [lib/features/language_cards/presentation/progress/progress_page.dart](../../lib/features/language_cards/presentation/progress/progress_page.dart) add a fixed-height slot directly below the `AccuracyGauge` and above the `RecentAnswersRow`; render `Text(motivationFor(session.accuracy) ?? '')` wrapped in `AnimatedSwitcher(duration: 250ms, transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c))` keyed by the message string so bucket-crossings fade between messages (depends on T030, T031, T032)
- [ ] T051 [US3] First-card animated swipe preview: extend [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart) with a one-shot preview animation that runs only on the very first card of a session (mount-time check: `ref.watch(sessionProvider).history.isEmpty` AND no prior preview run for this card instance). The preview *drives the same drag-offset that the user's gesture writes to* (so it reuses the rotation and color-tint logic from T035/T036 unchanged — it really looks like the card is being swiped). Sequence via a single `AnimationController(duration: 1600ms)` plus a `TweenSequence<double>` over `dragDx` (named constants per [[Common CodeStyle]]):     1. 0 → 0 for the first 400 ms (pause so the user can see the card);     2. 0 → +20% width over 350 ms with `Curves.easeInOut` (slides right, green tint fades in, ~9° rotation);     3. +20% → 0 over 250 ms with `Curves.easeInOut` (snaps back);     4. 0 → -20% width over 350 ms with `Curves.easeInOut` (slides left, red tint, opposite rotation);     5. -20% → 0 over 250 ms with `Curves.easeInOut` (snaps back, ready for the user).     20% is well below the 25% commit threshold from T025, so the preview cannot accidentally commit; additionally, the SwipeableCard's commit check is suppressed while `previewActive == true`. Cancellation: any `Listener.onPointerDown` on the card during the preview stops the controller, snaps `dragDx` back to 0 over 100 ms, sets `previewActive = false`, and hands control to the normal `GestureDetector`; the preview never resumes on the same card instance. The preview re-runs naturally after `restart()` because `history.isEmpty` becomes true again on the new first card (depends on T025, T035, T036)

**Checkpoint**: every reachable user state has deliberate UI (Constitution Principle II satisfied), including the four gaps flagged by `/speckit-analyze`: card-to-card transition (T042), empty↔cards transition (T027), tab-re-entry counter re-trigger (T015 + T039), first-card affordance hint (T051).

---

## Phase 6: Polish & Cross-Cutting Concerns

- [ ] T045 [P] Run `fvm flutter analyze` and resolve every warning (quality gate per [[Common CodeStyle]])
- [ ] T046 [P] Run `fvm flutter test` and confirm every test from T021 is green
- [ ] T047 Write [README.md](../../README.md) per Constitution Principle I — sections: "Что сделано" (working features), "Архитектура и почему" (Riverpod codegen, go_router shell, Clean Architecture for one feature, custom swipe over a package, repository abstraction over const seed), "Что упрощено намеренно" (no widget/Patrol tests, no persistence, single locale, restart wipes best streak), "Что улучшил бы при большем времени" (Patrol happy-path test, persistence via Drift or SharedPreferences, more cards, language switcher); cite [[Flutter Rules]] / [[Clean Architecture]] / [[Common CodeStyle]] / [[Unit Testing Guide]] as the source of conventions, do not restate them
- [ ] T048 Run the 11-step manual verification from [quickstart.md](quickstart.md) end-to-end on a real device or simulator; verify the empty state, the `accuracy: —` zero-state on Progress, and hot-restart behavior; capture friction notes for the Loom script
- [ ] T049 Record Loom (2–3 min): launch → swipe a few right + wrong → show streak + reset → switch to Progress → return → exhaust deck → restart; talk through the **non-trivial decision** (custom swipe gesture + animation vs. a swipe package) per assignment requirement
- [ ] T050 Final review against [Constitution v1.0.0](../../.specify/memory/constitution.md): (a) every non-trivial choice appears in README; (b) every reachable state has deliberate UI

---

## Dependencies & Execution Order

### Phase dependencies

- **Phase 1 (Setup)**: no dependencies — start immediately.
- **Phase 2 (Foundational)**: depends on Phase 1 — blocks all user stories.
- **Phase 3 (US1)**: depends on Phase 2 completion.
- **Phase 4 (US2)**: depends on Phase 2 completion; can run in parallel with Phase 3.
- **Phase 5 (US3)**: depends on Phase 3 and Phase 4 completion (US3 enhances widgets created in US1 and US2).
- **Phase 6 (Polish)**: depends on whichever user stories you intend to ship.

### User-story dependencies

- **US1**: depends on Phase 2 only; no other story dependencies. Shippable as MVP on its own.
- **US2**: depends on Phase 2 only. Could be implemented before US1 in theory, but the spec priority and the Loom narrative both want US1 first.
- **US3**: enhances `SwipeableCard` (US1) and `ProgressPage` (US2). Therefore depends on T025 and T031 at minimum. Some US3 tasks (T035–T042) can run in parallel once their target widgets exist.

### Within each user story

- Tests (US1 only) MUST be written and FAILING before T022 lands.
- Entities → repositories → DI → router → presentation widgets → wiring.
- Code generation (`build_runner`) must run after any `@riverpod` change (T018 after T014/T015; T023 after T022).

### Parallel opportunities

- All Setup tasks marked [P] (T003, T004, T005, T007) can run in parallel after T002.
- All Foundational tasks marked [P] (T008–T012) can run in parallel — they touch distinct files.
- US1 test tasks T020 and T021 can be written in parallel with each other (different files / sections), but both must precede T022.
- US3 polish tasks T035–T042 marked [P] all touch distinct files and can be implemented in parallel.
- Polish gates T045 and T046 can run in parallel.

---

## Parallel example: Phase 2 Foundational

```bash
# After T007 (skeleton directories exist), launch in parallel:
Task: "T008 Create Card entity in lib/.../entities/card.dart"
Task: "T009 Create Answer enum in lib/.../entities/answer.dart"
Task: "T010 Create SessionState in lib/.../entities/session_state.dart"
Task: "T011 Create abstract CardsRepository in lib/.../repositories/cards_repository.dart"
Task: "T012 Create sample cards seed in lib/.../datasources/sample_cards_seed.dart"
```

## Parallel example: Phase 5 polish

```bash
# After Phases 3 and 4 complete, US3 enhancements can run in parallel:
Task: "T035 Add card rotation in swipeable_card.dart"
Task: "T036 Add color tint overlay in swipeable_card.dart"   # same file as T035 — serialize these two
Task: "T037 Add haptic feedback ref.listen in cards_page.dart"
Task: "T038 Animate streak counter in cards_page.dart"        # same file as T037 — serialize
Task: "T039 Animate progress numbers in progress_page.dart"
Task: "T040 Implement RecentAnswersRow widget"                # different file — truly parallel
```

(Note: tasks marked [P] are *candidates* for parallelism; T035 and T036 both edit `swipeable_card.dart`, so they should still be sequenced even though both are [P] — the rule is "different files".)

---

## Implementation strategy

### MVP first (User Story 1 only)

1. Phase 1 — Setup (T001–T007).
2. Phase 2 — Foundational (T008–T019). ⚠ critical.
3. Phase 3 — US1 (T020–T029).
4. STOP and validate: complete the deck, see empty state, see restart.
5. Loom-record this state if time runs out — the assignment is satisfied at MVP level.

### Incremental delivery

1. MVP done → US2 (T030–T034) → Progress screen works.
2. US2 done → US3 (T035–T044) → all UX polish in place.
3. US3 done → Polish (T045–T050) → analyze, README, Loom.

### Time budget for a 5–6 hour run

- Phase 1 Setup: ~30 min.
- Phase 2 Foundational: ~75 min (+15 min vs. earlier estimate to cover the deck-generation algorithm and its tests, T013/T052).
- Phase 3 US1 (incl. tests): ~90 min.
- Phase 4 US2: ~45 min.
- Phase 5 US3: ~75 min.
- Phase 6 Polish (README + Loom): ~30 min + recording time.

Total: ~5.5 h plus recording. If running short, drop US3 individual items first (rotation/tint cheapest to keep; recent-answers row cheapest to drop), then drop animated counters.

---

## Notes

- [P] tasks = different files, no dependencies; same-file [P] tasks still need to be serialized.
- Commit after each task or at logical group boundaries — the project's `extensions.yml` enables an optional `/speckit-git-commit` hook between phases.
- After any `@riverpod` change, regenerate with `fvm dart run build_runner build --delete-conflicting-outputs` (or leave `watch` running in another terminal).
- Constitution Principle I (architecture in README) and Principle II (UX in unspecified areas) are validated by T047 and T050 respectively.
- Cite vault notes (`[[Flutter Rules]]`, `[[Clean Architecture]]`, `[[Common CodeStyle]]`, `[[Unit Testing Guide]]`) in README rather than restating their content — the README's job is the *why* of this project's choices, not a recap of the org codestyle.
