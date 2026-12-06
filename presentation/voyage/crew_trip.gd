class_name CrewTrip
extends RefCounted
## Pure rule: where the landing party is while a ship digs inland treasure.
## The crew walk the land path from the landing beach to the X, dig, and walk
## back, spread over the action's duration. Presentation only.

const WALK_OUT_END: float = 0.4
const WALK_BACK_START: float = 0.6


## Land path (tile cells) the crew walk for `spot`; empty if none exists.
static func path_for(state: VoyageState, spot: TreasureSpot) -> Array[Vector2i]:
	return LandPath.find(state.map, spot.beach, spot.tile)


## Distance along the path as a fraction of its length: 0 at the beach, 1 at
## the X. -1.0 when no crew are out (not a dig).
static func reach(kind: int, progress_ticks: int, total_ticks: int) -> float:
	if kind != Ship.ActionKind.DIG or total_ticks <= 0:
		return -1.0
	var t: float = clampf(float(progress_ticks) / float(total_ticks), 0.0, 1.0)
	if t < WALK_OUT_END:
		return t / WALK_OUT_END
	if t < WALK_BACK_START:
		return 1.0
	return (1.0 - t) / (1.0 - WALK_BACK_START)


## Point (tile units, cell centres) a fraction `r` along `path`; null if the
## path is empty.
static func point_on(path: Array[Vector2i], r: float) -> Variant:
	if path.is_empty():
		return null
	var at: float = clampf(r, 0.0, 1.0) * float(path.size() - 1)
	var i: int = mini(int(at), path.size() - 1)
	var j: int = mini(i + 1, path.size() - 1)
	var a: Vector2 = Vector2(path[i]) + Vector2(0.5, 0.5)
	var b: Vector2 = Vector2(path[j]) + Vector2(0.5, 0.5)
	return a.lerp(b, at - float(i))


## True while the crew are at the X (digging), not walking.
static func is_digging(r: float) -> bool:
	return r >= 1.0


## Crew offset from the ship's position in tiles, or null if none are out.
static func offset(ship: Ship, path: Array[Vector2i]) -> Variant:
	var r: float = reach(ship.action_kind, ship.action_progress_ticks, ship.action_total_ticks)
	if r < 0.0:
		return null
	var p: Variant = point_on(path, r)
	if p == null:
		return null
	var world: Vector2 = p
	return world - ship.position
