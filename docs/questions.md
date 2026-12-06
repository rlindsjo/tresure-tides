# Questions for the owner

Open questions first. When answered, move the question to "Answered" with the answer, and record the outcome in `decisions.md`.

## Open
- Fog ideas, to decide after Playtest 1 (owner wants to see the plain fog first, 2026-12-05):
  - A wider see-through fog edge (1 to 2 tiles of partly transparent fog beyond vision); presentation only.
  - A spyglass pickup that widens vision for a while or reveals one area (simulation rule, like bottles; M4?).
  - Parrot scouts: a command that sends a parrot ahead to reveal fog; rivals could scout too (new sim unit; M4 or M7; balance against the Explorer captain).
- Check at Playtest 3 (real phone): is tapping the home port (dock plus 1 tile of slop) easy enough with a finger, or should the slop widen, or should a tap anywhere on the home island go home? Owner tested on a laptop (2026-12-06).
- Harbour buildings art (needed by M5): render the pirate kit's 3D models to sprites, assemble from tiles, or use another Kenney 2D pack?
- Sound and music (needed by M4): which source?
  - Owner idea (2026-12-06): a voice "Ahoy!" when a ship is selected and "Aye aye!" when it is given a target (fits the M2b ship selection). Even without sound, a short caption by the ship could show the line; explore later.
- Landscape only, or portrait on phones as well?
- Harbour buildings art (needed by M5): render the pirate kit's 3D models to sprites, assemble from tiles, or use another Kenney 2D pack?
- Sound and music (needed by M4): which source?
- Landscape only, or portrait on phones as well?
- Fleet (owner idea after Playtest 1, 2026-12-06: start with one ship, gain more as resources allow, possibly bought for gold at another port rather than at home; directing several ships is less easy than following one). The design has one flagship in version 1 and a fleet of up to 3 in M7. Questions:
  1. When: move the fleet ahead of M3 (recommended, since AI and paint shots depend on how many ships a captain has), or keep it in M7?
  2. Where ships come from: bought during a voyage at a claimed harbour island with gold on board (recommended), built in the harbour between voyages from wood, fish and workers, or both?
  3. Cap: up to 3 ships per captain (recommended)?
  4. Controls: tap a ship (or its icon in a ship strip) to select it, then tap to order it; ships without orders wait where they are (recommended), or do simple jobs on their own?
- Final captain names and personalities.

## Answered
- Fleet? **Yes, before M3: start with one ship, buy more during a voyage at a claimed harbour island with gold on board, up to 3 per captain; tap a ship (or its icon) to select it, then tap to order; idle ships wait** (owner, 2026-12-06).
- Vision shape, given the spikes at the circle's tips? **A straighter edge: octagon, radius 5.5** (owner, 2026-12-06, Playtest 1).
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
