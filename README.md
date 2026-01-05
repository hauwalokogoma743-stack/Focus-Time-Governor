# Focus-Time-Governor

Focus-Time-Governor is a set of on-chain coordination primitives, written in Clarity for the Stacks blockchain, that help users protect their focus while still allowing healthy breaks and urgent interruptions.

This project is organized as a Clarinet workspace with two core smart contracts:

- `smart-do-not-disturb`
- `micro-break-scheduler`

No cross-contract calls or traits are used. Each contract is self-contained and focuses on a single responsibility.

## Concept Overview

Knowledge workers often struggle to balance deep focus, necessary micro-breaks, and urgent communication. Focus-Time-Governor models this as three concerns:

1. **Smart Do-Not-Disturb (DND)**  
   A configurable gate that decides whether incoming interactions should be allowed based on focus state and priority rules.

2. **Micro-Break Scheduling**  
   A simple scheduler that detects when focus quality degrades and recommends/restores short breaks.

3. **Emergency Unlock**  
   A controlled override path for important contacts to bypass DND, with explicit approval recorded on-chain.

## Contract: `smart-do-not-disturb`

The `smart-do-not-disturb` contract manages focused work sessions and interruption rules.

### Responsibilities

- Track whether global DND mode is enabled.
- Maintain an owner-controlled focus score that approximates current concentration.
- Store a simple calendar/busy flag to represent whether the user is in a scheduled event.
- Maintain a registry of priority contacts that are allowed to reach the user even when DND is active.
- Handle an **emergency unlock** flow where priority contacts can request and receive explicit approval for one-time overrides.

### Key Data Points

- **Owner principal** – the controlling identity for configuration changes.
- **Focus score (int)** – set by the owner; higher means deeper focus.
- **Busy flag (bool)** – when `true`, the user is assumed to be in a meeting or focus block.
- **DND active (bool)** – whether the DND gate is currently on.
- **Priority contacts (principal set)** – who is allowed special treatment.
- **Emergency requests (map)** – pending override requests keyed by requester principal.

### Example Workflows

- Owner enables DND before starting a deep work session.  
- Owner updates focus score and busy context as their schedule changes.  
- A priority contact registers once and can later request an emergency unlock.  
- Owner approves or rejects emergency unlock requests, leaving an auditable trail of decisions.

## Contract: `micro-break-scheduler`

The `micro-break-scheduler` contract manages short restorative breaks that are triggered when focus quality degrades.

### Responsibilities

- Track a simple focus session anchored to `block-height`.
- Record focus samples as integer scores over time.
- Derive a coarse trend (improving / stable / degrading) from recent samples.
- Maintain the state of a scheduled or active micro-break.

### Key Data Points

- **Session start block (optional)** – when the current focus session began.
- **Configured session length (uint)** – how long the owner expects to focus.
- **Recent focus samples (fixed-size buffer)** – last few scores for trend detection.
- **Break status** – `none`, `scheduled`, or `active`.
- **Break length (uint)** – duration of the current or next break.

### Example Workflows

- Owner starts a focus session for a desired number of blocks.  
- As they work, they periodically record focus samples.  
- When focus degrades according to simple rules, the contract marks that a micro-break is needed.  
- Owner schedules a break and later marks it as completed; future samples can start a new session.

## Branching Model

This repository uses a simple two-branch model:

- **`main`** – contains Clarinet project initialization files and this `README.md`. No custom contract logic lives here.
- **`development`** – contains the concrete smart contract implementations and PR details.

All feature work, including the two contracts above, is done on `development` and merged into `main` via a pull request.

## Development

### Prerequisites

- Clarinet installed and available on your PATH.
- A working Stacks development environment.

### Useful Commands

From the project root:

- `clarinet check` – type-check and validate all contracts.
- `clarinet test` – run any project tests (none are required for this demo, but can be added later).

### Project Structure (Relevant Files)

- `Clarinet.toml` – Clarinet workspace configuration.
- `package.json` – Node tooling configuration produced by Clarinet.
- `contracts/smart-do-not-disturb.clar` – Smart DND and emergency unlock logic (on `development`).
- `contracts/micro-break-scheduler.clar` – Micro-break scheduling logic (on `development`).
- `PR-DETAILS.md` – Pull request description for merging `development` into `main`.

## Safety and Simplicity

- The contracts deliberately avoid traits and cross-contract calls to keep the design simple and auditable.
- Focus scores and calendar context are modeled as on-chain state set by the owner; there is no off-chain oracle dependency.
- All state transitions are deterministic and based only on provided inputs and on-chain data.

## Future Extensions

Potential future work includes:

- Adding richer calendar context (e.g. multiple event types).
- Integrating more nuanced focus metrics or streak tracking.
- Layering a client application that uses these contracts to coordinate UI/notifications.
