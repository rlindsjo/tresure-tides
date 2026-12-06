# Decisions

Newest first. One entry per decision: date, decision, reason, who decided.

## 2026-12-06 Shore loot, new milestone M2c (owner)
- New milestone M2c Shore loot between M2b and M3. Reason: the AI (M3) must score loot where it really lies, and balance should not be done twice; Playtest 1b then covers fleet and shore loot together. Decided by: owner.
- Land loot is fetched from the shore: wood crates and wrecks lie on beach sand at the water's edge; the ship stops on the sea beside them while a small boat fetches the loot. Treasure may lie inland; a boat lands the crew on the nearest beach and they walk to the X, dig and walk back, so inland spots take longer. A boat also rows ashore to raise a claim flag. Fish stay as floating crates at sea, collected by sailing over them. Reason: realism, and the sea is left for sailing, fighting and fishing. Decided by: owner.
- Boats and crew are presentation only; the ship's stop timer is the simulation rule (real crew units no earlier than M7). Reason: much less work, same choices for the player. Decided by: owner (orchestrator's recommendation).
- Partly salvaged wrecks still keep what did not fit (unchanged). Confirmed by: owner.

## 2026-12-06 M2b Fleet (owner's answers and orchestrator's choices)
- A ship costs 10 gold, paid from the buying ship's purse; spent gold is gone and does not count for ranking. Reason: reachable with 2 to 3 wrecks or a treasure, but a real trade-off; tune in M3. Decided by: owner.
- Only sloops can be bought in M2b; the shipyard (M5) may add bigger classes at higher prices. Decided by: owner.
- Buying: a Buy button shows when the selected ship is stopped on the dock of a harbour island its captain holds; it is greyed out if the purse is short or the fleet is full. The new ship waits beside that dock; selection stays on the buyer. Decided by: owner.
- Ships get their own ids from the voyage id allocator: captains first (ids 1..N, unchanged), then the starting ships in slot order, then bought ships. Every system iterates ships by ship id, so contested crates, wrecks and claims go to the lower ship id (the same order as before for one ship each). Reason: stable, deterministic, keeps old outcomes. Decided by: orchestrator.
- Ship orders (sail to, claim, cancel, buy) carry a ship id and are rejected unless the ship belongs to the issuing captain. Replay format version 2; the two M1 replays are re-recorded, not migrated (their results must not change). Decided by: orchestrator.
- A bought ship appears on the first free sea cell beside the dock (N, E, S, W, then NE, SE, SW, NW), or on the dock if all are taken, with the buyer's heading, empty and without orders. Reason: the buyer sits on the dock, and two ships on one spot would read as one. Decided by: orchestrator.
- A captain's fog is revealed by all its ships, and a rival is visible if any of the viewer's ships sees it. Decided by: orchestrator (follows the design: vision per ship).

## 2026-12-06 Playtest 1 feedback (owner)
- Vision becomes an octagon of radius 5.5 (flat sides facing up, down, left and right) for both fog and rival visibility. Reason: the owner still saw spikes on the circle's edge and asked for a straighter edge. Decided by: owner.
- Tapping the minimap moves the camera to that spot on the map (the camera stops following; Recentre brings it back). The whole-map overview opened from the minimap is removed. Reason: the owner expected the tap to go there, not open a "medium map". Decided by: owner.
- Home islands become proper islands with grass inside them: about 12 to 18 tiles instead of 3 to 5 sand tiles. Reason: a tiny islet as a home port felt wrong; small islands and reefs elsewhere stay. Decided by: owner (size chosen by orchestrator).
- Home island implementation: docks move to 6-8 tiles from each edge (were 4-6) so the corner side of the dock holds a 12-18 tile island with grass inside; home-island rock chance is 0 so grass is guaranteed (at least 2 tiles, retried up to 30 times per island). Map sizes unchanged. The generated replay was re-recorded with `--generated` (its script follows the new map's sites). Reason: smallest change that fits an island with an interior. Decided by: implementer.
- Fleet comes before M3 as a new milestone, M2b Fleet. Each captain starts with one sloop and may buy more during a voyage at a harbour island they have claimed, paying with gold on board, up to 3 ships. The player taps a ship (or its icon in a ship strip) to select it and then taps to order it; ships without orders wait. Reason: directing several ships is more interesting than following one, and the AI (M3) and paint shots must be built for fleets from the start. Decided by: owner (orchestrator's recommendations accepted).
- Zoom range and map size may grow later, once several ships share the map; revisit at the next playtest. Decided by: owner.
- Home land keeps the 2-tile edge margin like all land (no one-tile channels behind a home island where crates or wrecks could spawn). Decided by: orchestrator.
- Crate points keep at least `MapRules.LOOT_DOCK_MIN_CHEBYSHEV` (2) from every home dock, like wrecks and treasure; the validator checks it. Reason: a crate in the port's tap area could not be targeted. Decided by: orchestrator.
- Going home by tap requires tapping the home port (the dock or a cell next to it), not anywhere on the home island; the rest of the island behaves like other land. Reason: later an island may hold treasure or several ports. Decided by: owner.
- Fog is "sea mist", an opaque soft blue-grey (#8FA3B3) with only smooth, faint variation; old chart and dark storm stay selectable in `FogStyle`. HUD panels get a dark blue fill and a light border so they never merge with the fog. Reason: black fog merged with the dark HUD panels; the owner preferred the grey but found the first, blocky grain distracting. Decided by: owner.
- All art stays a placeholder that can be swapped later; it lives only in `presentation/`. Decided by: owner.

## 2026-12-05 Agent scripts must fail closed
- Every script an agent writes (probes, mutation runners) uses `set -euo pipefail`, `cd <dir> || exit 1` and absolute paths only. Reason: a reviewer's script with a garbled `cd` ran in the owner's main checkout, because agent shells start there. Decided by: orchestrator.

## 2026-12-05 M2 scope (owner's answers)
- A treasure spot known to the player shows through fog (map and minimap) and tapping it sails to its access tile, even unexplored. Reason: that is what a map piece is for. Decided by: owner.
- The fog outline is rounded by a shader (threshold over the filtered mask); the reveal rule stays as it is. Reason: the owner noticed spikes at the four tips of the revealed circle. Decided by: orchestrator, prompted by the owner.
- A claim flag (or white unclaimed pennant) stands on the island tile nearest its dock and shows exactly when that tile is explored. Reason: simplest rule that never draws a flag hidden under fog. Decided by: orchestrator (reviewer's finding).
- Unexplored fog is fully opaque; only its edge is soft. Reason: the spec's 85% let island shapes show through, leaking the map. Decided by: orchestrator.
- Terrain is drawn with 32 px quarter tiles chosen from each corner's neighbours. Reason: whole Kenney tiles drew strip ends and thin strips (about 17% of land) as flat squares; the pack has corner and edge pieces but no concave sea corner, which stays plain sand. Decided by: orchestrator (reviewer's finding).
- Accepted: a tap on fogged land gives "nearest sea" while fogged sea gives SailTo(cell), so a tap hints land from sea. Reason: SailTo onto land would be rejected anyway, and the player cannot see the difference before tapping. Decided by: orchestrator (reviewer's nit).
- Rivals sit at their home docks in M2; AI comes in M3. Reason: Playtest 1 is about sailing feel and map size. Decided by: owner.
- Explored tiles show terrain, crates, wrecks, claims and known treasure live; rival ships show only within the player's 5-tile vision (same measure as the fog). Decided by: owner.
- Playtests start from a plain debug start panel (3 or 4 captains, 5/10/15 min, seed or random, restart); the end of a voyage shows a minimal results overlay. The real mode picker and end screen stay in M4. Decided by: owner.
- Within the design (orchestrator): landscape only; the player is slot 0; captain colours by slot red, blue, green, yellow; default zoom about 20 x 11 tiles; fog drawn as a soft dark tint, no art; full M2 spec in `docs/specs/m2.md`. Decided by: orchestrator.
- Tapping a known treasure X goes to dig before the harbour-island claim rule. Reason: the more specific target wins; the first spec order made the X on a harbour island claim the island. Decided by: orchestrator.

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

## 2026-12-05 Agents work in their own git worktrees
- From M1 T3 on, each implementer works in its own git worktree (in the session scratchpad) on its task branch; the repo folder stays on `main` and changes only when reviewed work is merged. Reason: agents checking out task branches in the shared folder moved the owner's other windows off `main`, and parallel tasks would collide. Decided by: owner (proposed by orchestrator).

## 2026-12-05 M1 rules (owner's answers)
- A cargo slot holds 1 wood or 1 fish. Gold is carried in an unlimited purse that does not use slots (it can still be lost later, like cargo). Reason: keeps the sloop's go-home choice sharp. Decided by: owner.
- For ranking, wood, fish and gold are each worth 1. Reason: simple; tune at M3 balancing. Decided by: owner.
- Treasure spots start hidden. About a third of wrecks hold a map piece that reveals the nearest spot to the salvager only. Bottles (M4) and the map maker (M5) will use the same reveal. Decided by: owner.
- Rivals can take a claimed island by docking at it for 3 s, like a first claim. Decided by: owner (proposed by orchestrator).
- Claimed-island income is banked directly, so it cannot be lost to paint. Decided by: owner (proposed by orchestrator).
- Captains who tie on banked value share the better placement and its bonus. Decided by: owner (proposed by orchestrator).
- Cargo still on board when the timer runs out is lost. Decided by: owner (proposed by orchestrator).
- Banking takes time: a ship stopped at its home dock unloads one item every 0.5 s (each cargo slot is one item, the gold purse is one item); leaving early keeps the rest on board. Reason: lets the home dock become congested later. Decided by: owner.
- Dock work goes first: a stopped ship banks at its home dock, or claims an island it was ordered to claim, before any automatic salvage or digging. Reason: explicit orders should feel responsive; a ship parked at home beside a wreck must not loop salvage-bank. Decided by: owner.
- Wrecks and treasure access tiles are at least 2 tiles (Chebyshev, so never adjacent) from every home dock and harbour-island dock; the validator enforces it. Reason: no free, riskless hauls at a dock. Decided by: owner.
- Fairness fallback: if the generator needs too many retries or makes samey maps under the strict rule, fairness may instead ignore each dock's 1 to 2 worst sites among its nearest loot sites (so one far-off site does not fail a map), accepting that some maps are slightly less fair. The orchestrator may switch without asking again and reports it. Decided by: owner.
- Map fairness: for each home dock, the mean sea-path distance to its nearest 6 loot sites (wrecks, treasure, claimable island docks); the largest mean is at most 1.15 x the smallest. Decided by: owner.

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

## 2026-12-05 Crew morale deferred to M7
- Crew morale (rises with banking, raids and trade; falls while scrubbing paint or being hit; affects reload, salvage and claim speed; possibly tied to the tavern and fish) is a stretch goal for M7, not version 1. Reason: paint already slows a painted ship, so morale would double the penalty and add balancing and screen clutter before the core voyage is playtested. Decided by: owner.

## 2026-12-05 Paint stays until cleaned
- Paint coverage replaces the timed "fouled" effect: each hit adds 25% coverage, slowing the ship 10% per 25%; the crew scrubs it off slowly at sea (25% per 20 s) and fully in 3 s at the home dock; 100% coverage drenches the ship, then drops to 75%. Reason: the visible paint and the rule become the same thing, and heavy paint gives a reason to sail home. Decided by: owner.
- Paint is drawn as glossy, dripping slime from a per-ship paint mask and a shader, with splash and mist particles, cleaned off in patches. Reason: owner's request; needs no extra art. Decided by: owner.

## 2026-12-05 Project set up
- Godot 4, GDScript only, 2D. Reason: one codebase for iOS, Android, web and desktop; GDScript is required for web export. Decided by: owner.
- Logic in `src/` separate from `presentation/`, command-based and deterministic, so presentation is swappable and networking can be added later. Decided by: owner.
- Art: Kenney pirate pack (CC0), copied into `assets/kenney_pirate-pack/`. Decided by: owner.
