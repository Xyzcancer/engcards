# Implementation Plan: Language Cards

**Branch**: `001-language-cards` | **Date**: 2026-05-15 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-language-cards/spec.md`

## Summary

A two-screen Flutter mobile app for learning foreign words via swipeable
cards. The card screen renders a stack of ~24 cards **generated** at
session start from a const vocabulary of correct pairs — about half are
kept correct, the other half have their translation swapped with another
vocabulary entry's translation (no accidental real-pair matches). The
learner judges each pair with a horizontal swipe (right = "I think this
is correct", left = "I think this is wrong"), with snap-back when
released below threshold. A live streak counter increments on each
right answer and resets on each wrong one. A second screen summarises
session progress: current streak, best streak, correct/wrong counts,
accuracy %, plus a small visualization. Session state is in memory
only — restarting the app starts fresh, and each "начать заново"
re-runs the deck generation so consecutive sessions are materially
different (different words flipped, different wrong translations).

The stack is fixed by the in-vault Flutter conventions
([[Flutter Rules]], [[Clean Architecture]], [[Common CodeStyle]],
[[Unit Testing Guide]]): **FVM** for tooling, **Riverpod with code
generation** (`@riverpod` + `riverpod_annotation`) for state,
**go_router** with `StatefulShellRoute.indexedStack` for the
two-tab shell, **feature-based Clean Architecture** with a repository
boundary even for the hardcoded card seed (so `domain/` stays
infrastructure-free). The headline mechanic — custom swipe with rotation,
color tint, snap-back, and exit animation — is implemented directly
on `GestureDetector` + `AnimationController` rather than via a swipe
package, because the assignment explicitly grades on "working swipe
with physics" and a package would obscure the work.

## Technical Context

**Language/Version**: Dart 3.x / Flutter SDK constraint **`^3.7.0`**
(per [[Flutter Rules]]). Concrete versions taken from the FVM-pinned
Flutter SDK on the dev machine.

**Tooling**: **FVM** for all CLI work (`fvm flutter …`, `fvm dart …`).
Code generation runs through `fvm dart run build_runner build
--delete-conflicting-outputs` after any change to `@riverpod` providers
or `part '*.g.dart'` directives.

**Primary Dependencies**:
- `flutter_riverpod` + `riverpod_annotation` — state management (codegen,
  no parallel state libraries per [[Flutter Rules]]).
- `go_router` — navigation (only router, per [[Flutter Rules]]); the
  two-tab shell uses `StatefulShellRoute.indexedStack` so each tab's
  state survives switching tabs without our own `IndexedStack`.
- Built-in `flutter/services` → `HapticFeedback`.
- Built-in `flutter/animation` → `AnimationController`, `CurvedAnimation`.
- Dev: `flutter_test`, `riverpod_generator`, `build_runner`, `flutter_lints`.

No card-swipe packages, no animation packages, no haptics packages — the
swipe physics and animations are part of what the assignment grades, so
they are written by hand. README will document this choice
(Constitution Principle I).

**Storage**: in-memory only. The `CardsRepository` abstract lives in
`features/language_cards/domain/repositories/`; the implementation
`CardsDataRepository` in `features/language_cards/data/repositories/`
holds an injected `Random` and **generates** a fresh deck per
`initialDeck()` invocation from a const vocabulary in
`data/datasources/vocabulary.dart` (~24 correct pairs; see
[research.md R7](research.md#r7-sample-data-delivery--generative-deck-from-a-vocabulary)).
No local persistence, no remote backend. Explicit non-goal per spec
Assumptions.

**Testing**: per [[Unit Testing Guide]] — `fvm flutter test` for unit
tests under `test/` mirroring `lib/`. Notifier tests use
`ProviderContainer` with `overrides` (a `FakeCardsRepository`) and
`addTearDown(container.dispose)`. Widget / Patrol integration tests are
out of scope for the 5–6 hour budget; this exclusion is documented in
README per Principle I.

**Target Platform**: iOS 13+ and Android API 24+ (Flutter mobile).
Web/desktop out of scope.

**Project Type**: mobile-app (single Flutter project; no separate backend).

**Performance Goals**: 60 fps during card drag and exit animation on
mid-range mobile devices. SC-002 from the spec: commit animation ≤1 s,
snap-back ≤400 ms.

**Constraints**:
- Linter: base `flutter_lints` with project toggles
  `prefer_single_quotes` and `unawaited_futures` enabled
  ([[Common CodeStyle]] / [[Flutter Rules]]).
- Dependency rule (Clean Architecture, [[Clean Architecture]]):
  `presentation → domain ← data`. `domain/` imports nothing from
  Flutter, `data/`, or `presentation/`.
- No `BuildContext` reaches the notifier. Navigation calls go through
  `appRouterProvider`; localization (none required in this scope) would
  stay in widgets.
- Notifier business logic does NOT live in
  `WidgetsBinding.addPostFrameCallback` — it lives in `build()` and
  notifier methods per [[Flutter Rules]].
- Every reachable user state has deliberate UI (Constitution Principle II).

**Scale/Scope**: 2 screens (cards, progress), 1 reusable swipeable
card widget, 1 session notifier, 1 cards repository, ~20 hardcoded
card entries. Target LOC budget: under ~900 non-test lines.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Constitution: [constitution.md](../../.specify/memory/constitution.md) v1.0.0

| # | Principle | How this plan complies | Status |
|---|-----------|------------------------|--------|
| I | Architecture decisions live in README | Every non-trivial decision (Riverpod codegen, go_router shell, Clean Architecture even for hardcoded seed, custom swipe, no widget tests) is mirrored in `README.md` with the alternative considered. Vault-note conventions are *cited* in the README rather than restated, so README stays short. | PASS |
| II | UX in unspecified areas is mandatory | Plan explicitly enumerates every UX gap from the spec and assigns an implementation slot: empty state with "начать заново", drag rotation + color tint + snap-back, haptic on commit, animated streak counter, animated progress numbers + last-10 ✓/✗ chain, zero-state on progress. Each becomes a P2/P3 task in `/speckit-tasks`. | PASS |

**Initial gate result**: PASS — no violations.

(Re-evaluated post-design at the bottom of this file.)

## Project Structure

### Documentation (this feature)

```text
specs/001-language-cards/
├── plan.md              # this file
├── research.md          # Phase 0 — decision log
├── data-model.md        # Phase 1 — entities + invariants
├── quickstart.md        # Phase 1 — bring-up + manual verification
├── contracts/
│   └── session-state.md # Phase 1 — Session notifier API surface
├── checklists/
│   └── requirements.md  # from /speckit-specify
└── tasks.md             # produced by /speckit-tasks
```

### Source Code (repository root)

Feature-based Clean Architecture per [[Clean Architecture]]. The whole
app is one feature (`language_cards`) with two presentation surfaces;
making two separate features would be inflated for the scope and would
force a shared-state dance across feature trees. The router shell lives
in `core/` because it is feature-agnostic.

```text
lib/
├── main.dart                       # runApp(ProviderScope(child: App()))
├── app.dart                        # MaterialApp.router(routerConfig: ref.watch(appRouterProvider))
├── core/
│   └── router/
│       ├── app_router.dart         # GoRouter + StatefulShellRoute.indexedStack
│       └── app_router.g.dart       # generated
└── features/
    └── language_cards/
        ├── di/
        │   ├── session_providers.dart   # @riverpod class Session  + part '*.g.dart'
        │   └── cards_repository_provider.dart
        ├── domain/
        │   ├── entities/
        │   │   ├── card.dart            # Card
        │   │   ├── answer.dart          # enum Answer { right, wrong }
        │   │   └── session_state.dart   # immutable SessionState
        │   └── repositories/
        │       └── cards_repository.dart   # abstract CardsRepository
        ├── data/
        │   ├── datasources/
        │   │   └── vocabulary.dart         # const list of (foreign, translation) correct pairs
        │   └── repositories/
        │       └── cards_data_repository.dart  # generates Card deck from vocabulary per call
        └── presentation/
            ├── cards/
            │   ├── cards_page.dart         # streak header + stack body
            │   └── widgets/
            │       ├── swipeable_card.dart # gesture + tint + rotation + animations
            │       ├── card_stack.dart     # peek of next card under top
            │       └── empty_state.dart    # "начать заново" CTA
            └── progress/
                ├── progress_page.dart      # animated counters + gauge + history
                └── widgets/
                    ├── accuracy_gauge.dart # CustomPainter
                    └── recent_answers_row.dart

test/
└── features/
    └── language_cards/
        ├── di/
        │   └── session_test.dart                # ProviderContainer + FakeCardsRepository
        └── data/
            └── cards_data_repository_test.dart  # generation invariants (seeded Random)

analysis_options.yaml               # include: flutter_lints + toggles
pubspec.yaml
README.md                           # architecture decisions per Principle I
.fvmrc                              # FVM pinned Flutter version (if not present)
```

**Structure Decision**: single feature `features/language_cards`, with
domain/data/presentation/di subfolders per [[Clean Architecture]].
Router shell lives in `core/router/`. All Riverpod providers — including
the `Session` notifier and the `CardsRepository` provider — live under
the feature's `di/`. The `CardsRepository` abstract boundary is kept
even though there is only a hardcoded implementation: the cost is a few
lines, and the upside is that `domain/` literally cannot import the
sample data, which keeps the layers honest and makes the
`FakeCardsRepository` test override trivial. The README will explain
this choice as a *deliberate* one for a small project rather than
ceremony.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No constitution violations. There is one trade-off worth noting that
is **not** a violation but warrants the README treatment:

| Trade-off | Why kept | Simpler alternative rejected because |
|-----------|----------|---------------------------------------|
| Repository abstraction even though there is no remote / DB | Required by [[Clean Architecture]] dependency rule; keeps `domain/` free of `data/` imports and gives the test a clean override point via `ProviderContainer.overrides`. **Plus**: it's the natural seam for hiding the deck-generation algorithm (R7) — `Session.build()` doesn't know whether the deck came from a hardcoded list or a generator. | Inlining the vocabulary in the widget skips the abstraction but couples `domain/` to a concrete data source, forces tests to construct the notifier with a stub by hand, and makes the generation algorithm leak across layers. |
| Generative deck instead of a hardcoded `List<Card>` (R7) | Same vocabulary → different decks per session means the learner judges *translations*, not memorised wrong pairs. ~25 extra lines, but a noticeably stronger demo. | A hardcoded `List<Card>` is shorter but the same `Ball → стол` would always be the wrong example, weakening the product story. The assignment explicitly permits hardcoded data, so this is a *deliberate* choice for product quality, not a forced one. |

---

## Post-Design Constitution Re-Check (Phase 1 closeout)

After completing Phase 1 artifacts (`research.md`, `data-model.md`,
`contracts/session-state.md`, `quickstart.md`):

| # | Principle | Post-design status |
|---|-----------|--------------------|
| I | Architecture decisions live in README | Still PASS. Phase-1 artifacts record the *what*; README will summarise the *why* during implementation. Vault notes are cited rather than restated so README stays short and reviewer-friendly. No design decision sits only in code. |
| II | UX in unspecified areas is mandatory | Still PASS. `data-model.md` records the answer-history list (drives the last-10 ✓/✗ strip). `session-state.md` makes the deck-exhausted state and zero-state explicit. No reachable state is undefined. |

### Gaps surfaced by `/speckit-analyze` and resolved here

Constitution Principle II re-audit identified four reachable states
whose UI was implicit rather than deliberate. Each is now pinned to a
concrete task and an explicit `research.md` decision:

| Gap | Resolution | Where pinned |
|---|---|---|
| Card-to-card transition during exit animation (what does the screen do during the 250 ms between cards?) | `CardStack` drives outgoing exit + incoming peek-to-top with a single 250 ms `AnimationController`; outgoing card snapshot retained until the controller completes. | research.md R2 expanded; tasks.md T042 rewritten |
| Empty state ↔ fresh deck transition (instant pop on restart) | `AnimatedSwitcher(duration: 200ms)` wraps the cards-page body in *both* directions — symmetric fade on deck-exhausted and on restart. | research.md R4 expanded; tasks.md T027 rewritten |
| Count-up animation only on first Progress visit (re-entry shows static numbers because the tab is kept-alive by `StatefulShellRoute.indexedStack`) | `@riverpod ProgressVisitCount` exposed by the shell; incremented on bottom-nav switches to Progress; used as the `ValueKey` on each `TweenAnimationBuilder<int>` so the animation re-fires on every tab re-entry. | research.md R13 (new); tasks.md T015 + T039 |
| First-launch user has no signal that the card is swipe-able | One-shot animated preview on the very first card of each session: right slide (20% width, green tint, slight rotation) + snap-back + left slide + snap-back; drives the *same* `dragDx` used by real user drags so rotation/tint logic is reused; cancelled on first user pointer-down; never repeats within a session; re-runs after `restart()` because `history.isEmpty` becomes true again. | research.md R14 (new); tasks.md T051 (new) |

**Post-design gate**: PASS. Ready for `/speckit-tasks`. (Re-validated
after the four gaps above were closed — original `/speckit-tasks` run
produced T001–T050; T051 added; T015/T025/T027/T039/T042 amended.)
