# Feature Specification: Language Cards

**Feature Branch**: `001-language-cards`

**Created**: 2026-05-15

**Status**: Draft

**Input**: User description: "Mini-app for learning foreign words via swipeable cards, with a streak counter and a progress screen. See full task description in conversation."

## User Scenarios & Testing *(mandatory)*

### User Story 1 — Learn words by swiping cards (Priority: P1)

The learner opens the app and sees a stack of cards. The top card shows a
foreign word and a candidate Russian translation. The learner judges whether
the translation is correct: swipe right if correct, swipe left if wrong.
The card flies away in the chosen direction and the next card appears.
A live counter on the card screen shows the current streak of consecutive
correct answers; a single wrong answer resets it to zero.

**Why this priority**: this is the entire core of the product. Without working
swipe-with-physics, the streak logic, and a usable card screen there is no
demo to record. Everything else in this spec assumes this loop exists.

**Independent Test**: launch the app, complete the full deck (≥20 cards) using
a mix of correct and incorrect swipes; verify that (a) every card resolves to
exactly one side, (b) cards released below the velocity/distance threshold
snap back, (c) the streak counter increments on right-swipe-on-correct-pair
and on left-swipe-on-wrong-pair, and resets to 0 on the opposite combinations,
(d) when the deck is exhausted a deliberate empty state is shown.

**Acceptance Scenarios**:

1. **Given** a fresh deck with the top card showing "Doll → кукла",
   **When** the learner drags the card past the right-side commit threshold
   and releases, **Then** the card flies off to the right, the streak
   increments by 1, and the next card becomes the top card.
2. **Given** the top card shows "Ball → стол" (wrong pair),
   **When** the learner swipes left past the commit threshold,
   **Then** the card flies off to the left, the streak increments by 1
   (the learner correctly rejected a wrong pair), and the next card appears.
3. **Given** the top card shows "Doll → кукла" (correct pair),
   **When** the learner swipes left past the commit threshold,
   **Then** the answer is marked wrong, the streak resets to 0, the card flies
   off to the left, and the next card appears.
4. **Given** the learner is dragging the top card halfway to the right,
   **When** the learner releases below the velocity-and-distance commit
   threshold, **Then** the card animates back to its rest position with no
   answer recorded and the streak unchanged.
5. **Given** the last card in the deck has just been resolved,
   **When** the resolve animation finishes, **Then** the empty state appears
   with a clearly labeled "начать заново" action that restarts the deck.

---

### User Story 2 — See session progress (Priority: P2)

After or during a learning session the learner opens a progress screen that
summarizes how the session went: current streak, best streak this session,
counts of correct and incorrect answers, and accuracy as a percentage. A
visualization makes the numbers feel tangible rather than just listed.

**Why this priority**: meaningful feedback is what makes the loop satisfying.
Without it the swipe screen is a toy. It is P2 because the swipe loop must
work first; this screen has no value on an empty session.

**Independent Test**: complete a known sequence of answers (e.g., 6 correct,
4 wrong, in any order) then open the progress screen; verify the four
numbers and the percentage match the expected values, and that the screen
remains stable if revisited without further answers.

**Acceptance Scenarios**:

1. **Given** the learner has just answered 6 correctly and 4 incorrectly
   in this session, **When** the learner opens the progress screen,
   **Then** the screen shows correct=6, incorrect=4, accuracy=60%, and
   a non-empty current streak and best streak consistent with the actual
   answer sequence.
2. **Given** the learner has not answered any card yet,
   **When** the learner opens the progress screen,
   **Then** the screen displays a coherent zero-state (all counters 0,
   accuracy presented sensibly e.g. "—" rather than "NaN%" or "0%").
3. **Given** the learner returns to cards after viewing progress,
   **When** the learner answers another card,
   **Then** the progress screen, when reopened, reflects the new answer.

---

### User Story 3 — UX polish surfaces (Priority: P3)

While using the core loop the learner experiences feedback that makes the
swipe feel deliberate: the card tilts as it is dragged, a color tint hints
at the pending answer, a haptic taps on commit, the streak counter animates
when it grows, and recent answers can be seen as a chain of ✓/✗ icons on
the progress screen.

**Why this priority**: explicitly called out in the assignment as
"приветствуется". Each item is independently shippable and the demo is
noticeably stronger when several are present. P3 because the app is
functional without any of them.

**Independent Test**: each item is verifiable on its own — drag a card
halfway and observe rotation and tint; commit a swipe and feel the haptic;
trigger a streak increment and observe the counter animation; complete
several answers and open progress to see the recent-answers chain.

**Acceptance Scenarios**:

1. **Given** the learner is dragging the top card,
   **When** the horizontal displacement increases,
   **Then** the card's rotation angle increases proportionally to the
   displacement, and a green (right) or red (left) overlay/tint fades in
   in proportion to the same displacement.
2. **Given** a swipe is committed,
   **When** the answer is registered,
   **Then** a short haptic tap fires (distinct or identical for
   correct/incorrect is acceptable — the choice is documented in README).
3. **Given** the learner is on the progress screen,
   **When** the screen first appears,
   **Then** the four numeric values count up from 0 to their final values
   over a short animation, and the last 10 answers are shown as a row of
   ✓ and ✗ icons in chronological order.
4. **Given** the learner is on the progress screen with at least one
   answer recorded, **When** the screen renders,
   **Then** a short motivational message appears in a fixed slot,
   chosen from a small finite set of strings based on which bucket the
   current accuracy falls into (e.g. an encouraging line at low
   accuracy, a congratulatory line at high accuracy); the same accuracy
   always yields the same message. When `accuracy` is `null`
   (zero-state), no motivational message is shown.

---

### Edge Cases

- **Below-threshold release**: card returns to rest without recording an
  answer or changing the streak.
- **Deck exhausted**: empty state with a "начать заново" action that
  reshuffles or replays the deck (decision documented in README); progress
  numbers behavior on restart documented in README.
- **Rapid consecutive swipes**: each card resolves to exactly one answer;
  inputs received during the exit animation of the previous card must not
  produce double-counts or skip cards.
- **Drag interrupted by entering progress screen**: returning to cards
  shows the same top card in rest position with no answer recorded.
- **First launch / zero answers**: progress screen shows a coherent
  zero-state, not "NaN%" or empty placeholders.
- **Streak rollover**: streak grows monotonically while correct answers
  continue; the moment a wrong answer is recorded, the streak displayed
  on the card screen visibly transitions to 0.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST display foreign-word cards one at a time as a
  visual stack, with the top card being the only one the learner can act on.
- **FR-002**: System MUST present at least 20 cards per session,
  containing a deliberate mix of correct and incorrect (foreign-word,
  Russian-translation) pairs, with both classes always represented.
  Card source is implementation-internal (no backend, no remote sync).
- **FR-003**: System MUST accept horizontal drag gestures on the top card
  and resolve a release as either a committed swipe or a snap-back, based
  on a combined distance-and-velocity threshold.
- **FR-004**: System MUST treat a committed right-swipe as "user claims
  the pair is correct" and a committed left-swipe as "user claims the pair
  is wrong"; the system then compares against ground truth to mark the
  answer right or wrong.
- **FR-005**: System MUST maintain a per-session streak counter that
  increments on every right answer and resets to 0 on every wrong answer,
  and MUST display it on the card screen.
- **FR-006**: System MUST animate committed swipes off-screen in the
  direction of the swipe, then bring the next card to the top.
- **FR-007**: System MUST animate snap-backs smoothly to the rest
  position without recording an answer.
- **FR-008**: System MUST present a dedicated empty state when the deck
  is exhausted, including a clearly labeled "начать заново" action that
  begins a new session.
- **FR-009**: System MUST provide a separate progress screen, reachable
  from the card screen via either a button or a bottom-nav entry, and
  reachable in both directions without losing session state.
- **FR-010**: Progress screen MUST display, at minimum: current streak,
  best streak this session, correct count, incorrect count, and accuracy
  as a percentage of total answers.
- **FR-011**: Progress screen MUST present a visualization of progress
  (specific form is a designer's-choice; it must be more than the bare
  numeric list).
- **FR-012**: System MUST persist session state in memory across
  navigation between the card screen and the progress screen, and MUST NOT
  persist it across app restarts.
- **FR-013**: System MUST handle the zero-answers state on the progress
  screen coherently (no `NaN%`, no division-by-zero artifacts).

### Key Entities

- **Card**: a (foreign-word, candidate-translation, is-correct) triple.
  `is-correct` is the ground truth used to score the learner's swipe.
- **Session**: in-memory state for one play-through, holding the ordered
  remaining deck, the answer history (ordered list of right/wrong outcomes),
  the current streak, and the best streak so far.
- **Answer**: an outcome (right / wrong) recorded the moment a swipe is
  committed; together they form the session's answer history.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A learner can complete a full deck (≥20 cards) end-to-end
  in a single sitting without encountering a broken or undefined state.
- **SC-002**: Every committed swipe resolves within one second of release
  (animation included), and every snap-back returns to rest within 400 ms.
- **SC-003**: 100% of cards released below the commit threshold return to
  rest with no answer recorded and no change to the streak.
- **SC-004**: The four numbers shown on the progress screen exactly match
  the recorded session answer history for any sequence of answers a learner
  can produce.
- **SC-005**: Every reachable user state — first launch, mid-session,
  progress screen, deck exhausted, restart — presents a deliberate UI; the
  reviewer never sees a blank screen, an error string, or a placeholder
  asset on any path explored in the Loom video.

## Assumptions

- The vocabulary of correct translations lives in source; no backend, no remote sync, no auth. The actual deck shown each session may be derived from this vocabulary (composition decided at session start) rather than stored verbatim — the spec does not constrain the implementation.
- Session state lives in memory only; restarting the app starts a new
  session with the streak at 0 and the answer history empty.
- Target platform is iOS and/or Android (Flutter mobile); web/desktop
  parity is out of scope for the test assignment.
- Only Russian translations are shown; no language switcher is implemented.
- "начать заново" reshuffles the deck for variety; if shuffling is
  considered out of scope it MUST be documented in the README per
  principle I.
- Accessibility (screen readers, dynamic type beyond defaults) is out of
  scope for v1; basic readable contrast is in scope.
- Architectural choices (state management, directory layout, package
  selection) are deferred to the implementer and MUST be documented in the
  README per the project constitution.
