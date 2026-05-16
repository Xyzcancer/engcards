# Quickstart — Language Cards

How to bring this project up on a fresh machine, run it, and verify
that the headline acceptance scenarios pass by hand. This file is the
reviewer's runbook for the Loom recording.

## Prerequisites

- **FVM** (`fvm --version`) — the project pins Flutter via FVM per
  [[Flutter Rules]]. Install:
  `brew tap leoafarias/fvm && brew install fvm`.
- A Flutter SDK installed under FVM matching the constraint in
  `pubspec.yaml` (`^3.7.0`). After cloning:
  `fvm install` (reads `.fvmrc`).
- An iOS Simulator (Xcode) or Android Emulator (Android Studio) — or a
  real device with USB debugging enabled.

No backend, no database, no auth, no env vars.

A reviewer who does NOT have FVM installed can substitute `flutter` /
`dart` for `fvm flutter` / `fvm dart` in every command below — the
project does not require FVM at runtime, FVM only ensures the SDK
version matches the org default.

## Bring it up

```bash
# from repo root
fvm flutter pub get

# generate Riverpod / go_router provider code
fvm dart run build_runner build --delete-conflicting-outputs

# run on whichever device is connected (or specify with -d)
fvm flutter run
# fvm flutter run -d "iPhone 15"
# fvm flutter run -d "Pixel_7_API_34"
```

Hot reload (`r` in the run terminal) works for all UI tweaks. Hot
restart (`R`) re-creates the `ProviderScope` and starts a brand-new
session — useful when verifying restart semantics.

When iterating on a `@riverpod` provider, leave the generator running
in another terminal:

```bash
fvm dart run build_runner watch --delete-conflicting-outputs
```

## Manual verification — hits every spec acceptance scenario

1. **Launch** the app. Expected: cards screen with the first card
   visible, streak counter showing **0**.
2. **Right-swipe a correct pair** (e.g. "Doll → кукла"): card flies
   right, a light haptic fires, streak goes to **1**, next card appears.
3. **Right-swipe a wrong pair** (e.g. "Ball → стол"): card flies right,
   medium haptic, streak resets to **0** (you said "correct" but the
   pair was wrong).
4. **Left-swipe a wrong pair**: card flies left, light haptic, streak
   increments (you correctly rejected a wrong pair).
5. **Left-swipe a correct pair**: card flies left, medium haptic, streak
   resets to 0.
6. **Drag halfway and release** (below threshold): card snaps back to
   rest, streak unchanged, no haptic, no history entry.
7. **Open the Progress tab** (bottom nav). Expected: animated count-up
   of current streak, best streak, correct count, wrong count, accuracy
   percentage; circular accuracy gauge; row of last-10 ✓/✗ icons.
8. **Return to Cards tab**: same card still on top, drag state cleared,
   streak unchanged. Continue swiping. (Both tabs share the keep-alive
   `sessionProvider` via `StatefulShellRoute.indexedStack`.)
9. **Exhaust the deck** (resolve all cards): empty state appears with a
   clearly labelled **"начать заново"** button.
10. **Tap "начать заново"**: fresh shuffled deck, streak 0, best streak
    0, progress screen back to zero-state ("accuracy: —").
11. **Hot restart** (`R` in `fvm flutter run`): same as a fresh launch —
    confirms no session persistence between app runs.

If any of the above produces a blank screen, an error string, or a
placeholder asset, Principle II of the constitution has been violated
and the implementation is not yet done.

## Static analysis & tests

```bash
# linter (flutter_lints + prefer_single_quotes + unawaited_futures)
fvm flutter analyze

# unit tests (notifier logic via ProviderContainer + FakeCardsRepository)
fvm flutter test
# single file:
fvm flutter test test/features/language_cards/di/session_test.dart
```

Expected: zero analyzer warnings, all notifier tests green (streak
transitions, best-streak monotonicity, accuracy zero-state, restart
semantics). No widget tests in v1 — see README for the rationale.

## Reviewing the code in the order it was built

1. [pubspec.yaml](../../pubspec.yaml) — confirm
   `flutter_riverpod` + `riverpod_annotation` + `go_router` are the
   only non-built-in runtime deps; `riverpod_generator` +
   `build_runner` + `flutter_lints` in dev.
2. [analysis_options.yaml](../../analysis_options.yaml) — `flutter_lints`
   base + `prefer_single_quotes` + `unawaited_futures`.
3. [lib/features/language_cards/domain/](../../lib/features/language_cards/domain/) —
   read the immutable entities first; framework-agnostic Dart.
4. [lib/features/language_cards/data/](../../lib/features/language_cards/data/) —
   `CardsDataRepository` + the const seed list.
5. [lib/features/language_cards/di/session_providers.dart](../../lib/features/language_cards/di/session_providers.dart) —
   `@riverpod class Session`, ~50 hand-written lines.
6. [lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart](../../lib/features/language_cards/presentation/cards/widgets/swipeable_card.dart) —
   the custom gesture + animation work; this is the "non-trivial
   decision" for the Loom video.
7. [lib/core/router/app_router.dart](../../lib/core/router/app_router.dart) —
   go_router shell with `StatefulShellRoute.indexedStack`.
8. [test/features/language_cards/di/session_test.dart](../../test/features/language_cards/di/session_test.dart) —
   `ProviderContainer` + `FakeCardsRepository`; invariants for streak
   and accuracy.
9. [README.md](../../README.md) — why each non-trivial decision was made,
   what was simplified, what would change with more time.
