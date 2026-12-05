# Decisions

Newest first. One entry per decision: date, decision, reason, who decided.

## 2026-12-05 Crew morale deferred to M7
- Crew morale (rises with banking, raids and trade; falls while scrubbing paint or being hit; affects reload, salvage and claim speed; possibly tied to the tavern and fish) is a stretch goal for M7, not version 1. Reason: paint already slows a painted ship, so morale would double the penalty and add balancing and screen clutter before the core voyage is playtested. Decided by: owner.

## 2026-12-05 Paint stays until cleaned
- Paint coverage replaces the timed "fouled" effect: each hit adds 25% coverage, slowing the ship 10% per 25%; the crew scrubs it off slowly at sea (25% per 20 s) and fully in 3 s at the home dock; 100% coverage drenches the ship, then drops to 75%. Reason: the visible paint and the rule become the same thing, and heavy paint gives a reason to sail home. Decided by: owner.
- Paint is drawn as glossy, dripping slime from a per-ship paint mask and a shader, with splash and mist particles, cleaned off in patches. Reason: owner's request; needs no extra art. Decided by: owner.

## 2026-12-05 Project set up
- Godot 4, GDScript only, 2D. Reason: one codebase for iOS, Android, web and desktop; GDScript is required for web export. Decided by: owner.
- Logic in `src/` separate from `presentation/`, command-based and deterministic, so presentation is swappable and networking can be added later. Decided by: owner.
- Art: Kenney pirate pack (CC0), copied into `assets/kenney_pirate-pack/`. Decided by: owner.
