<!--
Sync Impact Report
==================
Version change: 0.0.0 → 1.0.0
Modified principles: none (initial ratification)
Added sections:
  - Core Principles (2 principles)
  - Governance
Removed sections:
  - Placeholder sections SECTION_2_NAME and SECTION_3_NAME (not used; project is a short-lived test assignment)
  - Placeholder principles 3-5 (not used; project keeps only 2 explicit principles)
Templates requiring updates:
  - ✅ .specify/templates/plan-template.md — no Constitution Check section to align; nothing to change
  - ✅ .specify/templates/spec-template.md — no constitution-derived mandatory sections to change
  - ✅ .specify/templates/tasks-template.md — no principle-driven task categories to add/remove
  - ✅ .claude/skills/speckit-*/SKILL.md — generic; no agent-name fixes needed
  - ✅ README.md — not yet created; principle I will guide its content when written
Follow-up TODOs: none
-->

# Language Cards Constitution

## Core Principles

### I. Architecture Decisions Live In README

Any non-trivial architectural choice (state-management library, directory layout,
data-flow shape, package choice with non-obvious tradeoffs) MUST be explained
in `README.md` — what was chosen, what alternative was rejected, and why.

Rationale: this project is graded partly on the *reasoning*, not just the
running app. Reviewers explicitly ask for the "why" in the README. Burying
intent in code comments or commit messages forces reviewers to dig; the README
is the one place they will read. Comments in code SHOULD NOT duplicate this —
they explain local nuance, not architecture.

Scope of "non-trivial": anything a reasonable Flutter developer might do
differently and that affects more than one file. Rendering a single widget
does not require a README entry; choosing Riverpod over Bloc does.

### II. UX Details In Unspecified Areas Are Mandatory

Wherever the assignment is silent — empty states, transitions, button affordances,
loading/disabled states, motion feedback, micro-copy — a deliberate, sensible
default MUST be chosen and implemented. "Not specified" is NOT an excuse to
ship a blank screen or a jarring transition.

Rationale: the assignment explicitly rewards "meaningful UX where the spec is
silent." Treating gaps as optional produces a thin demo that loses ground vs.
candidates who treat the gaps as the differentiator. The Loom video must be
able to show coherent behavior on every path the reviewer might explore.

Operationally: if a user can reach a state (cards exhausted, first-launch,
mid-swipe interrupted, returning from progress screen), that state has a
designed appearance and behavior — never an accidental one.

## Governance

This constitution governs the Language Cards test assignment. It supersedes
ad-hoc decisions during implementation. Amendments require updating this file
and bumping the version per the rules below; the amendment must be reflected
in the Sync Impact Report at the top.

Versioning policy (semantic):
- MAJOR — a principle is removed or its meaning is reversed.
- MINOR — a new principle or materially expanded guidance is added.
- PATCH — wording, clarifications, typo fixes; no semantic change.

Compliance review: before the final commit and before recording the Loom
video, verify that (a) the README explains every architectural choice that
was made, and (b) every reachable user state has intentional UX.

**Version**: 1.0.0 | **Ratified**: 2026-05-15 | **Last Amended**: 2026-05-15
