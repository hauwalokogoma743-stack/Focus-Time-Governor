# Focus governor contracts rollout

## Overview

This pull request wires the Focus-Time-Governor workspace for practical use by adding two self-contained Clarity contracts that govern do-not-disturb behavior and micro-break scheduling. The goal is to keep the on-chain logic small, explicit, and easy to reason about while staying within a simple two-branch workflow.

## Contracts

- `smart-do-not-disturb`  
  Manages global DND state, a focus score, a simple busy flag, priority contacts, and an emergency unlock flow for urgent interruptions.

- `micro-break-scheduler`  
  Tracks basic focus sessions, focus degradation streaks, and the lifecycle of short micro-breaks.

## Behavior Summary

### smart-do-not-disturb

- Stores an owner principal that controls all configuration changes.
- Keeps track of:
  - `dnd-active` – whether the global DND gate is currently on.
  - `focus-score` – an integer representing current focus intensity.
  - `is-busy` – a boolean flag used as a coarse calendar context.
- Maintains a map of priority contacts keyed by principal.
- Allows priority contacts to file an emergency unlock request, which the owner can approve or reject.
- Exposes a `can-interrupt` read-only function that combines DND status, focus score, busy flag, priority status, and emergency approval into a single yes/no decision.

### micro-break-scheduler

- Records ownership and a minimal representation of a focus session.
- Lets the owner start and end sessions with a target length in blocks.
- Collects focus samples as integer scores and tracks a simple "degrading streak" counter.
- When focus degrades several times in a row and no break is pending, automatically schedules a short micro-break.
- Provides functions to schedule, start, and complete breaks, with an option to reset the session when a break finishes.
- Offers read-only helpers for the current session snapshot, break status, and focus trend.

## Testing

- `clarinet check` has been run from the project root to validate both contracts and the Clarinet workspace configuration.

## Notes

- There are no traits or cross-contract calls; each contract is self-contained.
- All state transitions are implemented with straightforward data vars and maps to keep the design auditable.
- The branching model remains: `main` for initialization and documentation, `development` for contract code and PR details.