# Decisions archive

Implementation choices from finished milestones, moved out of `decisions.md` to keep it short. Still binding unless a newer decision overrides them.

## 2026-12-05 M1 T7 choices
- Places use standard competition ranking (10, 10, 5 gives 1, 1, 3); tied captains each get their place's bonus. Implements the owner's "ties share the better place". Decided by: orchestrator.
- Replay files store both the expected final hash and per-captain results; `verify()` reports results first. Re-recording requires `--reason`, stored in the file, plus a decisions or review-log entry. Reason: a re-record must never quietly hide a regression. Decided by: orchestrator (reviewer's finding).
- Replay files are tab-indented (refines serialisation contract rule 4) so diffs are reviewable. Decided by: orchestrator.
- Two replays: `m1_basic_loop.json` (hand-built map, includes contested crate and claim) and `m1_generated_map.json` (generated 4-captain map, map seed 14). The generated one must be re-recorded whenever the generator changes. Decided by: orchestrator.

## 2026-12-05 M1 T3 choices
- Map generator: wrecks dealt to the nearest docks, then a hill-climb moves loot toward the worst-off dock until fairness is 1.08 or better; no mirrored maps. Mean 1.00 attempts per map over 1,000 seeds; final ratios 1.00 to 1.08. The owner's fairness fallback is not needed. Decided by: orchestrator.
- After 200 failed attempts the generator calls `push_error` and returns the last candidate (invalid), departing from the spec's "always returns a valid map". Reason: never seen in practice (max 2 attempts in 1,000 seeds) and returning beats looping forever; tests assert validity, so it would fail loudly. Decided by: orchestrator (reviewer's finding).
- Home waters radius 4; islands kept 1 tile apart, 2 from the edge and 1 from home islets; islands 3 to 36 tiles; harbour docks prefer orthogonal neighbours. Decided by: orchestrator.
- Island shapes kept as generated (some small and thin). Reason: the owner judged the layout fine from a logical-tile preview; revisit at Playtest 1 with real sprites. Decided by: owner.
- `tools/test.sh` fails on "resources still in use at exit" or "ObjectDB instances leaked". Reason: a reference-cycle leak (a stored lambda capturing its owner) slipped past every test; it leaked once per generated map. Decided by: orchestrator.

## 2026-12-05 M1 T6 choices
- Crate ids are crate point indexes; ships passing over a crate collect it; the lower captain id wins a contested crate, wreck or spot. Decided by: orchestrator.
- Actions complete on the 60th qualifying tick; a different action never interrupts one in progress, except that dock work (banking, ordered claim) pre-empts salvage. Decided by: orchestrator, within the owner's rule.
- A wreck with only cargo the ship cannot fit is not a salvage target (no endless loop). A map piece is used up even when no hidden spot is left. Decided by: orchestrator.
- Claiming an island you already own just clears the order. Island income first pays 20 s after the claim. Decided by: orchestrator.
- Banking: the first item lands after 10 stopped ticks; moving resets the count. Decided by: orchestrator, within the owner's rule.

## 2026-12-05 M1 T4/T5 choices
- `Voyage.create` takes a ready `SeaMap` rather than a captain count; a generating factory comes with `MapGenerator`. Reason: tests can use small hand-made maps. Decided by: orchestrator (reviewer's suggestion).
- Fog is measured from the ship's exact position, not its cell centre. Reason: smoother reveal as ships move. Decided by: orchestrator.
- A new route skips the ship's own cell centre when it has 2+ cells. Reason: re-ordering mid-move made ships slide backwards; the straight line to a neighbour cell provably stays on sea. Decided by: orchestrator (reviewer's finding).
- Events carry the tick being run; `voyage_ended` carries duration_ticks - 1. Reason: all events from one step share one tick. Decided by: orchestrator.
- Home islets are separate from the 10 to 16 islands and are not validated as islands. Reason: the spec lists them apart from `islands`; they are scenery, not loot. Decided by: orchestrator.

## 2026-12-05 M1 technical choices (within the design)
- Full M1 spec in `docs/specs/m1.md`. Decided by: orchestrator.
- Turn rates: sloop 4.0, brigantine 2.5, galleon 1.5 rad/s; ships slow to as little as 30% while turning. Reason: the design says only quick/medium/slow. Decided by: orchestrator.
- Crates respawn 15 s after pickup; 12 to 20 crate points; 6 to 10 wrecks with 2 to 4 cargo and 1 to 3 gold; 5 to 8 claimable islands. Reason: starting points for M3 balancing. Decided by: orchestrator.
- Wrecks and treasure are collected automatically after stopping beside them for 3 s; partly salvaged wrecks keep what did not fit. Claiming is an explicit `Claim` command. Reason: follows the design's commands (sail to, target, claim). Decided by: orchestrator.
- Floating-point maths in the simulation, not fixed point. Reason: same build gives the same results; a later server-authoritative network design does not need cross-platform bit equality. Decided by: orchestrator.

## 2026-12-05 M0 setup choices
- Godot pinned to 4.7.2 stable, in /Applications, run as `godot` (or `$GODOT`). Reason: latest stable on the owner's machine at project start. Decided by: owner.
- Test framework: GUT, vendored in `addons/gut`. Reason: pure GDScript, simple headless CLI runner. Decided by: orchestrator, approved by owner.
- Renderer: Compatibility (OpenGL). Reason: required for web export and safest on mid-range phones. Decided by: orchestrator, approved by owner.
- Layering: `persistence` may use `harbour` (as well as `core` and `sim`), so it can save harbour state; `harbour` may use `core` and `sim`. Enforced by `tools/check_layers.sh`. Decided by: owner.
- Enum members are UPPER_CASE (Godot style guide). Reason: the layer check flags Godot node class names used as words in `src/`, so PascalCase members like `Tree` or `Label` would be rejected. Decided by: orchestrator.
- The layer check starts about 45 processes per file (about 14 s for 200 files). Make it a single pass only if `test.sh` gets slow. Reason: fast enough for M1 to M3. Decided by: orchestrator.
- `tools/simulate.sh` and `tools/export_all.sh` start as placeholders until M3 and M6. Reason: M0 only needs test and capture to work. Decided by: orchestrator, approved by owner.

