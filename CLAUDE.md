# Treasure Tides: instructions for Claude

A cartoon pirate game in Godot 4 (GDScript, 2D) for iOS, Android, web and desktop.
The full design is in `docs/design.md`. Read it before starting any milestone.

## How work is organised

- One **orchestrator** session runs the milestones in `docs/design.md` in order.
  It splits a milestone into small tasks, hands them to subagents, merges the
  results and runs every check.
- **Implementers** do one task each and run `tools/test.sh` before reporting.
- A **reviewer** reviews every piece of written code before it merges (see Review).
- The **owner** (the human) is the product owner and playtester. Involve them at
  the human gates in the milestone table and whenever something is unclear.

### Model choice: use the cheapest model that does the job well

| Model  | Use for |
|--------|---------|
| Opus   | Orchestration, architecture and design decisions, review of core invariants (determinism, economy, combat), hard debugging |
| Sonnet | Routine implementation, writing tests, presentation code, lightweight review of routine plumbing, presentation and tools |
| Haiku  | Mechanical work: running checks and summarising output, renames, formatting, listing or importing assets, updating docs from a clear spec |

When starting a subagent, pick its model explicitly. Escalate to a stronger
model only when the cheaper one has failed or the task needs judgment.

### Keeping token use down

- **Orchestrator:** start from `docs/status.md` and keep it current. Read only the parts of `design.md` the milestone needs. Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff. Do small doc edits yourself rather than starting an agent.
- **Clear points:** after every 2-3 merged tasks, at each session split and at each milestone end, update `docs/status.md`, copy the kickoff prompt to the owner's clipboard (`sed -n '/^---$/,/^---$/p' docs/kickoff.md | sed '1d;$d' | pbcopy`) and tell the owner in one line: "Good point to clear: /clear, then paste."
- **Opus writes little:** the Opus orchestrator keeps its own messages to the owner and to agents short (under 15 lines). Sonnet writes specs, code, docs and reports from the orchestrator's bullet points; Opus reviews and decides.
- **Briefs:** name the spec section and the files to change, so agents do not explore. Prefer fewer, larger tasks when work is closely linked.
- **Fixes:** send review findings back to the same implementer (it keeps its context) rather than starting a new agent.
- **Reports:** agents report in under 40 lines: files changed, choices beyond the spec, the `test.sh` summary line, and failure details only.
- **Test output:** Implementers and reviewers delegate tools/test.sh execution and output parsing to a Haiku subagent (or bash command returning only the summary line), keeping verbose GUT logs out of Opus's context. The bash form: `timeout 900 tools/test.sh > <scratchpad>/test.log 2>&1; echo "exit $?"; grep -E 'Passing Tests|Failing|ALL CHECKS|FAIL|ERROR' <scratchpad>/test.log | tail -20`, then read the log only around a failure. The orchestrator does the same on `main`.
- **Review depth by risk:**
  - *Core invariants* (determinism, the tick loop, ids and serialisation contracts, economy: loot, banking, prices, income, port safety; combat: paint, drenching; in `src/sim/` and `src/core/`): full Opus review with mutation probes on those rules.
  - *Routine state plumbing* (adding a command or field, wiring a rule that is already specified, like M2b T2 buying ships), presentation, tools and docs: Sonnet does a lightweight diff review (correctness, determinism, layering and test blockers only, at most 5 findings). Escalate to Opus if a check fails, the reviewer is unsure, or the task turns out to touch a core invariant.
  - The orchestrator decides the class when briefing the task and records it in the review log.
  - Never skip the review or the green `test.sh` before a merge.

## Asking the owner

When something is unclear, ambiguous or not covered by `docs/design.md`, **stop
and ask the owner**. Do not guess on anything that affects gameplay, structure
or scope.

- Present the question with the options you see and your recommendation.
- Record the question in `docs/questions.md`, and the answer in
  `docs/decisions.md` once it's given.
- Small technical choices inside the design's bounds can be made without asking.
  Record them in `docs/decisions.md` with a one-line reason.
- Always ask before changing a pillar, a non-goal or a milestone's scope.

## Code structure (hard rules)

```
src/                 game logic: plain GDScript, no nodes
  core/              ids, commands, events, seeded random, state hashing
  map/               map generation, tiles, validation, pathfinding grid
  sim/               voyage state, rules, ships, loot, paint shots, merchants, port safety, tick loop
  ai/                AI captains: observation, utility scoring, personalities
  harbour/           persistent harbour logic: buildings, production, economy
  persistence/       save and load, versioned migrations
presentation/        Godot scenes and nodes only: voyage, harbour, ui, input, audio
tests/               mirrors src/ (tests/unit/map, tests/unit/sim, ...), plus replays and balance sims
tools/               test.sh, check_layers.sh, simulate.sh, capture.sh, export_all.sh
assets/              third-party art and sound, each pack with its licence
docs/                design.md, status.md, decisions.md, questions.md, interventions.md, kickoff.md, specs/, reviews/
```

1. **Logic is separate from presentation.** Nothing in `src/` may extend `Node`,
   use the scene tree, `Input`, signals tied to nodes, `Time`, the global
   `randf()`/`randi()`, or load scenes. Use `RefCounted` or `Resource` classes.
2. **Dependencies point one way.** `presentation/` may use `src/`; `src/` never
   uses `presentation/`. Inside `src/`: `core` ← `map` ← `sim` ← `ai`;
   `harbour` and `persistence` may use `core` and read `sim` results;
   `persistence` may also use `harbour` to save it.
   `tools/check_layers.sh` enforces this and is part of `tools/test.sh`.
3. **Swappable presentation.** Presentation only reads state and events and
   sends commands. It must be possible to replace it (3D, text, test harness)
   without changing `src/`.
4. **Commands are the only way to change a voyage.** Player input, AI captains,
   tests and future network peers all send the same serialisable command
   objects, tagged with captain id and tick.
5. **Deterministic simulation.** Fixed 20 Hz tick, one seeded random generator
   owned by the simulation, no frame-rate or wall-clock dependence, stable
   iteration order. Same seed plus same commands gives an identical state hash.
6. **Networking-ready, not networked.** Commands, events and full state
   snapshots must serialise to and from plain dictionaries. Version 1 builds
   no networking.
7. Small, focused files and classes with clear names; typed GDScript
   (`var speed: float`, typed function signatures) everywhere.
8. Keep scene files (`.tscn`) small; build nodes in code where reasonable.
   Commit `.uid` and `.import` files; never commit `.godot/`.

## Tests (hard rules)

- **All game logic in `src/` has tests.** Every public behaviour of a module has
  at least one test; rules with edge cases (banking, fouling, port safety,
  timers) test the edges.
- Tests live in `tests/unit/<module>/test_<file>.gd`, mirroring `src/`.
  Test names state the behaviour: `test_drenched_ship_drops_half_its_cargo`.
- Every bug fix comes with a regression test that failed before the fix.
- Determinism, map validity, replays and save round-trips are tested as
  described in the Verification section of `docs/design.md`.
- A task is **not done** until `tools/test.sh` passes.

## Review

Every piece of written code is reviewed before it merges, by a different agent
from the one that wrote it. The review checks:

1. **Clarity:** is it easy to read, well named, in the right module?
2. **Gaps in logic:** missing cases, wrong rules compared to `docs/design.md`,
   determinism or layering violations.
3. **Gaps in testing:** untested behaviour, missing edge cases, weak assertions.

Findings are fixed (and re-reviewed if significant) before merging. Record every
round's findings, with severity and outcome, in `docs/reviews/<milestone>.md`
(for example `docs/reviews/m1.md`), as a record of how the workflow went.

## Commands

`simulate.sh` and `export_all.sh` are placeholders until M3 and M6.

| Command | What it does |
|---------|--------------|
| `tools/test.sh` | Layer check plus all unit, determinism, map and replay tests, headless |
| `tools/simulate.sh` | AI-vs-AI voyages headless; prints balance statistics |
| `tools/capture.sh` | Renders frames of a scripted voyage to PNG with Movie Maker mode |
| `tools/export_all.sh` | Builds every export preset |

## Environment

- Godot is installed at `/Applications/Godot.app`, linked as `godot` in
  `~/.local/bin`. Tool scripts use `${GODOT:-godot}`.
- Pinned Godot version: **4.7.2.stable**.
- Test framework: **GUT 9.7.1**, vendored in `addons/gut` (see decisions.md).
- **Stale class cache:** `.godot/` is not committed. When a merge adds a new
  `class_name` file, running the game from the repo folder can fail with
  `Could not find type "X" in the current scope`, because the class-name cache
  (`.godot/global_script_class_cache.cfg`) is out of date (loop rounds test in
  worktrees, so the main checkout's cache is never refreshed). Fix:
  `godot --headless --path . --import`, or open the project in the editor once.

## Logs to keep

- `docs/status.md`: current milestone, task states and notes for the next session; the orchestrator's starting point.
- `docs/decisions.md`: decisions and their reasons, newest first. Finished milestones' implementation choices move to `docs/decisions-archive.md`.
- `docs/questions.md`: open questions for the owner, and their answers.
- `docs/interventions.md`: every time the owner had to step in, with what went
  wrong and what would have prevented it. This log is the point of the project:
  keep it honest.
- `docs/reviews/<milestone>.md`: review findings per round and what was done
  about each.

## Git

- Work on short-lived branches per task; merge to `main` only after review and
  green tests.
- Commit messages say what changed and why.

## Loop rules (headless rounds)

`tools/run_milestone.sh` starts one fresh `claude -p` session per round. A round does exactly one task row.

- The script picks the row, tracks it as `doing` in its own local state file (`status.md` on `main` keeps the earlier state and the script makes no status commits), creates the worktree `<logdir>/wt/<task-id>` on branch `<task-id>` (lowercase, e.g. `m2c-t1`; a retry reuses the branch) and starts you inside it. Work and commit only there: never cd to the repo folder, never check out or merge into `main`, never create worktrees. If the branch is behind `main`, run `git merge main` first. Brief the implementer subagent(s) with the row's model. Wait for them in the foreground; never end the round while an agent runs.
- Review at the row's review depth (full-opus or light-sonnet) by a different agent. Send fixes to the same implementer.
- Tests and review run in the worktree. Run tests as `timeout 900 tools/test.sh > <scratchpad>/test.log 2>&1; echo "exit $?"; grep -E 'Passing Tests|Failing|ALL CHECKS|FAIL|ERROR' <scratchpad>/test.log | tail -20`.
- When done: on the branch, set the row `done`, update the notes in `status.md`, log reviews in `docs/reviews/<milestone>.md`, commit everything, and end with `LOOP_RESULT: done`. The script re-runs the tests in the worktree and merges the branch into `main`; red tests or a conflict turn the round into `failed`.
- Unclear or gameplay question, or a human gate: record it in `docs/questions.md`, write `NEEDS_OWNER: <one line>` in `status.md`, set the row `todo`, commit on the branch, and end with `LOOP_RESULT: needs_owner`.
- Failure: commit what you have on the branch, set the row `retry` (or `failed` if it was already `retry`) with a one-line reason in the notes, and end with `LOOP_RESULT: failed`.
- End states: `done` means row `done`; `needs_owner` means row `todo` plus a `NEEDS_OWNER:` line; `failed` means row `retry` or `failed`.
- Always end the final message with one line `LOOP_RESULT: done|failed|needs_owner`.
- On `failed` or `needs_owner` the script keeps the branch and brings only `docs/status.md`, `docs/questions.md` and `docs/reviews` to `main`. On a usage limit it commits your work in progress on the branch, waits for the reset and retries. The loop script sets a `needs_owner` row to `paused`, removes the `NEEDS_OWNER:` line and continues with other rows; a row that failed twice stays `failed` and is skipped. A row starting `[needs: ID,ID]` runs only when those rows are `done`; the script names the row in the prompt, so do that row, not the first todo row.
- In headless rounds skip clear points, `pbcopy` and interactive asking: `NEEDS_OWNER` replaces them.
- Never push. Edit `docs/interventions.md` only to add a true intervention.
