# Questions for the owner

Open questions first. When answered, move the question to "Answered" with the answer, and record the outcome in `decisions.md`.

## Open
- Vision shape (owner still sees spikes, 2026-12-06): with a whole-number radius the revealed tiles have a lone tip tile in each straight direction, for a circle or an octagon alike. Options: a) circle radius 5.5 (flat 5-tile sides, vision half a tile larger); b) octagon radius 5.5 (flat 3-tile sides, slightly smaller area); c) keep circle 5.0 and rely on the fog shader. Recommendation: a.
- Fog ideas, to decide after Playtest 1 (owner wants to see the plain fog first, 2026-12-05):
  - A wider see-through fog edge (1 to 2 tiles of partly transparent fog beyond vision); presentation only.
  - A spyglass pickup that widens vision for a while or reveals one area (simulation rule, like bottles; M4?).
  - Parrot scouts: a command that sends a parrot ahead to reveal fog; rivals could scout too (new sim unit; M4 or M7; balance against the Explorer captain).
- Harbour buildings art (needed by M5): render the pirate kit's 3D models to sprites, assemble from tiles, or use another Kenney 2D pack?
- Sound and music (needed by M4): which source?
- Landscape only, or portrait on phones as well?
- One flagship per player in version 1, or a small fleet?
- Final captain names and personalities.

## Answered
- Should a known treasure spot show and be tappable under fog? **Yes: the X shows through fog on map and minimap, and tapping it sails to the dig spot** (owner, 2026-12-05).
- What do rivals do in M2 (before AI)? **They sit at their home docks** (owner, 2026-12-05).
- What does the player see in explored areas out of sight? **Terrain, crates, wrecks and claims live on every explored tile; rival ships only within the 5-tile vision** (owner, 2026-12-05).
- How is a playtest voyage set up? **A plain debug start panel: 3 or 4 captains, 5/10/15 min, seed with a random button, restart** (owner, 2026-12-05).
- How does a voyage end in M2? **A minimal overlay with banked values and places; the real end screen is M4** (owner, 2026-12-05).
- When a ship could bank or claim and also salvage, which wins? **Dock work (banking, ordered claim) first** (owner, 2026-12-05).
- Keep wrecks and treasure away from docks? **Yes, at least 2 tiles from home and island docks** (owner, 2026-12-05).
- Widen the 15% fairness? **Only if needed: then ignore each dock's 1 to 2 worst nearby sites** (owner, 2026-12-05). Not needed: the generator averages 1.26 attempts per map.
- Can rivals take a claimed island? **Yes, by docking for 3 s** (owner, 2026-12-05).
- Is island income banked directly or carried? **Banked directly** (owner, 2026-12-05).
- How are ties placed? **Tied captains share the better place** (owner, 2026-12-05).
- Is unbanked cargo at the end lost? **Yes** (owner, 2026-12-05).
- Should banking take time? **Yes: one item every 0.5 s while stopped at the home dock; the purse counts as one item; leaving early keeps the rest** (owner, 2026-12-05).
- What does a cargo slot hold, and does gold use slots? **1 wood or fish per slot; gold in an unlimited purse** (owner, 2026-12-05).
- How much are wood and fish worth against gold for ranking? **All worth 1** (owner, 2026-12-05).
- How are treasure spots revealed in M1? **Some wrecks hold map pieces** (owner, 2026-12-05).
- How is home dock fairness measured? **Mean sea-path distance to the nearest 6 loot sites, within 15%** (owner, 2026-12-05).
- Layering: may `persistence` use `harbour`? **Yes, keep persistence → harbour allowed** (owner, 2026-12-05).
- Which Godot 4 version to pin? **Godot 4.7.2 stable**, installed in /Applications with a `godot` link in ~/.local/bin (owner, 2026-12-05).
