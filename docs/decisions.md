# Decisions

Newest first. One entry per decision: date, decision, reason, who decided.

## 2026-12-05 M0 setup choices
- Godot pinned to 4.7.2 stable, in /Applications, run as `godot` (or `$GODOT`). Reason: latest stable on the owner's machine at project start. Decided by: owner.
- Test framework: GUT, vendored in `addons/gut`. Reason: pure GDScript, simple headless CLI runner. Decided by: orchestrator, approved by owner.
- Renderer: Compatibility (OpenGL). Reason: required for web export and safest on mid-range phones. Decided by: orchestrator, approved by owner.
- Layering: `persistence` may use `harbour` (as well as `core` and `sim`), so it can save harbour state; `harbour` may use `core` and `sim`. Enforced by `tools/check_layers.sh`. Decided by: owner.
- Enum members are UPPER_CASE (Godot style guide). Reason: the layer check flags Godot node class names used as words in `src/`, so PascalCase members like `Tree` or `Label` would be rejected. Decided by: orchestrator.
- The layer check starts about 45 processes per file (about 14 s for 200 files). Make it a single pass only if `test.sh` gets slow. Reason: fast enough for M1 to M3. Decided by: orchestrator.
- `tools/simulate.sh` and `tools/export_all.sh` start as placeholders until M3 and M6. Reason: M0 only needs test and capture to work. Decided by: orchestrator, approved by owner.

## 2026-12-05 Crew morale deferred to M7
- Crew morale (rises with banking, raids and trade; falls while scrubbing paint or being hit; affects reload, salvage and claim speed; possibly tied to the tavern and fish) is a stretch goal for M7, not version 1. Reason: paint already slows a painted ship, so morale would double the penalty and add balancing and screen clutter before the core voyage is playtested. Decided by: owner.

## 2026-12-05 Paint stays until cleaned
- Paint coverage replaces the timed "fouled" effect: each hit adds 25% coverage, slowing the ship 10% per 25%; the crew scrubs it off slowly at sea (25% per 20 s) and fully in 3 s at the home dock; 100% coverage drenches the ship, then drops to 75%. Reason: the visible paint and the rule become the same thing, and heavy paint gives a reason to sail home. Decided by: owner.
- Paint is drawn as glossy, dripping slime from a per-ship paint mask and a shader, with splash and mist particles, cleaned off in patches. Reason: owner's request; needs no extra art. Decided by: owner.

## 2026-12-05 Project set up
- Godot 4, GDScript only, 2D. Reason: one codebase for iOS, Android, web and desktop; GDScript is required for web export. Decided by: owner.
- Logic in `src/` separate from `presentation/`, command-based and deterministic, so presentation is swappable and networking can be added later. Decided by: owner.
- Art: Kenney pirate pack (CC0), copied into `assets/kenney_pirate-pack/`. Decided by: owner.
