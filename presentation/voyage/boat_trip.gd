class_name BoatTrip
extends RefCounted
## Pure rule: where the small rowing boat is during a ship's claim, fetch or
## salvage. It rows from the ship to the shore target, waits, and rows back,
## spread over the action's duration. Presentation only; nothing is simulated.

const OUT_END: float = 0.3
const BACK_START: float = 0.7
## Distance (tiles) from the centre of the sea cell straight to the drawn sand
## edge: half a cell plus the coast outline's average outward growth.
const SAND_EDGE_TILES: float = 0.6
## Distance (tiles) from the boat's centre to its bow tip (16 px of 64).
const BOW_TILES: float = 0.25
## How far ahead of the boat's centre (tiles) the drawn coast stops it. Less than
## BOW_TILES, so the bow runs up onto the sand a little.
const BEACH_BOW_TILES: float = 0.1


## True for the actions that send a boat (dig sends crew on foot instead).
static func uses_boat(kind: int) -> bool:
	return kind == Ship.ActionKind.CLAIM or kind == Ship.ActionKind.FETCH \
			or kind == Ship.ActionKind.SALVAGE


## How far along the trip the boat is: 0 at the ship, 1 at the shore, 0 again
## when back. -1.0 means no boat.
static func reach(kind: int, progress_ticks: int, total_ticks: int) -> float:
	if not uses_boat(kind) or total_ticks <= 0:
		return -1.0
	var t: float = clampf(float(progress_ticks) / float(total_ticks), 0.0, 1.0)
	if t < OUT_END:
		return t / OUT_END
	if t < BACK_START:
		return 1.0
	return (1.0 - t) / (1.0 - BACK_START)


## The shore cell the boat rows to, or Ship.NO_CELL when there is none.
static func target_cell(state: VoyageState, ship: Ship) -> Vector2i:
	match ship.action_kind:
		Ship.ActionKind.FETCH, Ship.ActionKind.SALVAGE:
			return ship.action_tile
		Ship.ActionKind.CLAIM:
			var island: IslandSite = state.map.get_island(ship.action_target_id)
			if island != null:
				return LootVisibility.flag_cell(island)
	return Ship.NO_CELL


## Full offset (tiles) from the ship centre to the shore target, or null.
static func target_offset(state: VoyageState, ship: Ship) -> Variant:
	var cell: Vector2i = target_cell(state, ship)
	if cell == Ship.NO_CELL:
		return null
	return Vector2(cell) + Vector2(0.5, 0.5) - ship.position


## Where the boat stops for a full offset to the target: its bow tip just
## touches the sand edge along that direction (tiles from the ship centre).
## Pirates walk the rest of the way. Never beyond the target itself.
static func landing_offset(full: Vector2) -> Vector2:
	if full.length() < 0.001:
		return Vector2.ZERO
	var dir: Vector2 = full.normalized()
	var edge: float = SAND_EDGE_TILES / maxf(absf(dir.x), absf(dir.y))
	return dir * minf(maxf(edge - BOW_TILES, 0.0), full.length())


## Boat offset from the ship centre in tile units, or null if no boat is out.
## The boat stops at the water's edge, not at the target.
static func offset(state: VoyageState, ship: Ship) -> Variant:
	var r: float = reach(ship.action_kind, ship.action_progress_ticks, ship.action_total_ticks)
	if r < 0.0:
		return null
	var full: Variant = target_offset(state, ship)
	if full == null:
		return null
	var target: Vector2 = full
	return clipped_landing(state.map, ship.position, target) * r


static var _landing_key: Array = []
static var _landing: Vector2 = Vector2.ZERO


## landing_offset() cut at the drawn coast: where the boat stops and the pirates step out.
## The last answer is kept, as this is asked for every frame of a claim.
static func clipped_landing(map: SeaMap, from: Vector2, full: Vector2) -> Vector2:
	var key: Array = [map.get_instance_id(), from, full]
	if key != _landing_key:
		var route: Array[Vector2] = [from, from + landing_offset(full)]
		route = CoastShape.clip_route(map, route, BEACH_BOW_TILES)
		_landing = route[route.size() - 1] - from
		_landing_key = key
	return _landing


## True on the leg back to the ship, when the boat must face the ship.
static func is_returning(kind: int, progress_ticks: int, total_ticks: int) -> bool:
	if not uses_boat(kind) or total_ticks <= 0:
		return false
	return float(progress_ticks) / float(total_ticks) >= BACK_START


## Boat heading in radians for an offset from the ship: away from the ship on
## the way out and while waiting, towards it on the way back.
static func heading(offset_tiles: Vector2, returning: bool) -> float:
	var angle: float = offset_tiles.angle()
	return wrapf(angle + PI, -PI, PI) if returning else angle
