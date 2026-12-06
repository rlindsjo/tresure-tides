# Status

The orchestrator's starting point and the handoff between sessions. Keep it short
(under 40 lines) and update it whenever a task merges, a milestone ends or the
owner decides something. Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff.
Before a split, make sure the task table and the notes say exactly what is in flight.

**Updated:** 2026-12-06

## Milestones
- Done: M0 Setup, M1 Simulation core, M2 Playable voyage (Playtest 1 and its fixes done).
- Done: M2b Fleet (2026-12-06; spec `docs/specs/m2b.md`, reviews `docs/reviews/m2b.md`).
- **Current: M2c Shore loot, Session 1** (plan below; spec not written yet). Then Playtest 1b, then M3.

## First: auto-loop (owner-approved, before M2c Session 1)
- A Sonnet agent writes `tools/run_milestone.sh`: a loop of fresh `claude -p` sessions, one task each, driven by this file; stops on `NEEDS_OWNER` here (open question or human gate), on red tests or a task failing twice, and at milestone end.
- Permission allowlist in `.claude/settings.json` (godot, git, tools/*, edits in the repo; no push). Agents run in the foreground in `-p` mode (verify).
- Phone ping (PushNotification, Remote Control) on NEEDS_OWNER, a red stop and milestone end. Add the loop rules to CLAUDE.md.
- Lightweight review, then pilot it on M2c Session 1 and compare token use with this session.

## M2c plan (owner-approved, two sessions)
**Session 1: spec, simulation and tests (`src/`)**
- Write `docs/specs/m2c.md` from `design.md` Loot and `decisions.md` 2026-12-06; pick starting numbers for the beach-crate fetch time and the seconds per tile walked to inland treasure (orchestrator choices, logged).
- Map generation: wood crates and wrecks on beach sand beside the sea; fish patches at sea; treasure may lie inland with a landing beach; no wood crates on home islands. Validator, fairness and dock-distance rules cover the new placements.
- Rules: beach-crate fetch, beached-wreck salvage, inland dig time = base + walk; fish still taken by sailing over.
- Tap rules (`OrderPicker`): beach crate, beached wreck and inland treasure sail to the right sea cell.
- Expose what presentation needs to draw boats and crew without changing `src/` later (landing cell, target tile, action progress).
- Re-record `m1_generated_map` and `m2b_fleet` with a reason; adjust the fleet script if its loot moved.
- Review: full Opus review with mutation probes (economy rules). Merge when `tools/test.sh` passes.

**Session 2: presentation, capture, Playtest 1b handoff (fresh session from this file)**
- Draw: the boat for claiming and for fetching beach crates and wrecks; crew walking to inland treasure and back; wrecks lying on the beach; silvery bobbing fish with a darker outline (reuse `VoyageArt._draw_fish`); the home pier in two pieces up onto the beach with a stack of 1-3 darker crates.
- Lightweight Sonnet diff review; `tools/test.sh`.
- Done check: a captured replay shows a boat fetching beach loot and crew walking to treasure; the orchestrator inspects the frames. Then the M2c report and hand off to Playtest 1b (fleet control and shore loot).

## Open questions for the owner
See `docs/questions.md` (Open). None block M2b.

## Notes for the next session
- The claim stays 3 s; the boat is drawn only. Details of every M2c look are in `decisions.md` 2026-12-06 (Shore loot).
