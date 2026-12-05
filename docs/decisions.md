# Decisions

Newest first. One entry per decision: date, decision, reason, who decided.

## 2026-12-05 Project set up
- Godot 4, GDScript only, 2D. Reason: one codebase for iOS, Android, web and desktop; GDScript is required for web export. Decided by: owner.
- Logic in `src/` separate from `presentation/`, command-based and deterministic, so presentation is swappable and networking can be added later. Decided by: owner.
- Art: Kenney pirate pack (CC0), copied into `assets/kenney_pirate-pack/`. Decided by: owner.
