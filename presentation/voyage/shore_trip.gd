class_name ShoreTrip
extends RefCounted
## Pure rule: the small boat's and the landing party's whole trip during a
## salvage, wood fetch or dig (M2d). The boat rows from the ship along the
## water path (`BoatPath`, one tile or several) to the sand edge; the pirates
## step out and walk the land path (`LandPath`) to the crate, wreck or X, work,
## and everything runs back the same way. Phase lengths follow the simulation's
## own rowing and walking ticks, scaled to the action's real total (bonuses may
## shorten it). Presentation only; nothing is simulated. Positions are in tile
## units (cell centres at +0.5), world space, not relative to the ship.

## Fewest ticks the party is shown walking when the site needs no walking
## (a wreck on the beach), so they still step ashore instead of jumping.
const MIN_STEP_TICKS: int = 6
## Distance (tiles) from a shore cell centre to where the boat's bow touches
## the drawn sand edge: SAND_EDGE_TILES minus the bow length.
const BEACH_STEP: float = BoatTrip.SAND_EDGE_TILES - BoatTrip.BOW_TILES

## Boat route: ship centre, shore-cell centres, the point at the sand edge.
var water: Array[Vector2] = []
## Pirate route: the sand-edge point, the beach tile centre, then the land path
## to the target tile centre.
var land: Array[Vector2] = []
var row_frac: float = 0.0
var walk_frac: float = 0.0
## True for a dig (the pirate digs at the X, so presentation may bob it).
var is_dig: bool = false


static func applies(kind: int) -> bool:
	return kind == Ship.ActionKind.SALVAGE or kind == Ship.ActionKind.FETCH \
			or kind == Ship.ActionKind.DIG


## The trip for the ship's current action, or null when it has none (or the
## site is gone or unreachable).
static func plan(state: VoyageState, ship: Ship) -> ShoreTrip:
	var beach: Vector2i
	var target: Vector2i = ship.action_tile
	var boat: int
	var walk: int
	var nominal: int
	match ship.action_kind:
		Ship.ActionKind.SALVAGE:
			var w: Wreck = state.get_wreck(ship.action_target_id)
			if w == null:
				return null
			beach = w.tile
			boat = w.boat_tiles
			walk = 0
			nominal = SimConstants.salvage_ticks(boat)
		Ship.ActionKind.FETCH:
			var c: Crate = _crate(state, ship.action_target_id)
			if c == null:
				return null
			beach = c.beach
			boat = c.boat_tiles
			walk = c.walk_tiles
			nominal = SimConstants.fetch_ticks(walk, boat)
		Ship.ActionKind.DIG:
			var s: TreasureSpot = state.get_treasure(ship.action_target_id)
			if s == null:
				return null
			beach = s.beach
			boat = s.boat_tiles
			walk = s.walk_tiles
			nominal = SimConstants.dig_ticks(walk, boat)
		_:
			return null
	var trip := ShoreTrip.new()
	trip.is_dig = ship.action_kind == Ship.ActionKind.DIG
	trip.row_frac = float(SimConstants.ROW_TICKS_PER_TILE * boat) / float(nominal)
	trip.walk_frac = float(SimConstants.WALK_TICKS_PER_TILE * walk) / float(nominal)
	if not trip._build(state.map, ship, beach, target):
		return null
	return trip


static func _crate(state: VoyageState, id: int) -> Crate:
	for c: Crate in state.crates:
		if c.id == id:
			return c
	return null


func _build(map: SeaMap, ship: Ship, beach: Vector2i, target: Vector2i) -> bool:
	var cells: Array[Vector2i] = BoatPath.find(map, ship.cell(), beach)
	if cells.is_empty():
		return false
	water.append(ship.position)
	for i: int in range(1, cells.size()):
		water.append(Vector2(cells[i]) + Vector2(0.5, 0.5))
	var shore_centre: Vector2 = water[water.size() - 1] if cells.size() > 1 \
			else Vector2(cells[0]) + Vector2(0.5, 0.5)
	var beach_centre: Vector2 = Vector2(beach) + Vector2(0.5, 0.5)
	var step: Vector2 = (beach_centre - shore_centre).normalized() * BEACH_STEP
	water.append(shore_centre + step)
	land.append(shore_centre + step)
	var on_land: Array[Vector2i] = LandPath.find(map, beach, target)
	if on_land.is_empty():
		on_land = [beach] as Array[Vector2i]
	for cell: Vector2i in on_land:
		land.append(Vector2(cell) + Vector2(0.5, 0.5))
	return true


## Phase boundaries as fractions of the action: [boat out ends, walk out ends,
## walk back starts, boat back starts].
func _marks() -> Array[float]:
	var walk: float = walk_frac
	if walk <= 0.0:
		walk = 0.04
	var a: float = row_frac
	var b: float = minf(a + walk, 0.45)
	return [a, b, 1.0 - b, 1.0 - a] as Array[float]


func _t(progress: int, total: int) -> float:
	if total <= 0:
		return 0.0
	return clampf(float(progress) / float(total), 0.0, 1.0)


## How far along `route` (0..1 by length) the point at `r` is; world position.
static func point_along(route: Array[Vector2], r: float) -> Vector2:
	if route.size() == 1:
		return route[0]
	var total: float = 0.0
	for i: int in range(route.size() - 1):
		total += route[i].distance_to(route[i + 1])
	var left: float = clampf(r, 0.0, 1.0) * total
	for i: int in range(route.size() - 1):
		var seg: float = route[i].distance_to(route[i + 1])
		if left <= seg and seg > 0.0:
			return route[i].lerp(route[i + 1], left / seg)
		left -= seg
	return route[route.size() - 1]


## Boat reach along the water route: 0 at the ship, 1 at the sand edge.
func boat_reach(progress: int, total: int) -> float:
	var t: float = _t(progress, total)
	var m: Array[float] = _marks()
	if t < m[0]:
		return t / m[0] if m[0] > 0.0 else 1.0
	if t < m[3]:
		return 1.0
	return (1.0 - t) / (1.0 - m[3]) if m[3] < 1.0 else 0.0


func boat_position(progress: int, total: int) -> Vector2:
	return point_along(water, boat_reach(progress, total))


## True on the boat's way back (it then faces the ship).
func boat_returning(progress: int, total: int) -> bool:
	return _t(progress, total) >= _marks()[3]


## Boat heading (radians): along the current stretch of the water route, and
## reversed on the way back. Falls back to the last stretch when it is not
## moving (waiting at the shore).
func boat_heading(progress: int, total: int) -> float:
	var r: float = boat_reach(progress, total)
	var returning: bool = boat_returning(progress, total)
	var eps: float = 0.02
	var a: Vector2 = point_along(water, maxf(r - eps, 0.0) if r > eps else 0.0)
	var b: Vector2 = point_along(water, minf(r + eps, 1.0) if r < 1.0 - eps else 1.0)
	if r <= eps:
		b = point_along(water, eps)
	elif r >= 1.0 - eps:
		a = point_along(water, 1.0 - eps)
	var dir: Vector2 = b - a
	if dir.length() < 0.0001:
		return 0.0
	var angle: float = dir.angle()
	return wrapf(angle + PI, -PI, PI) if returning else angle


## Where the pirates are, or null when they are not out. They ride in the boat
## while it rows, walk the land route, and work at its end.
func crew_position(progress: int, total: int) -> Variant:
	var t: float = _t(progress, total)
	var m: Array[float] = _marks()
	if t < m[0] or t >= m[3]:
		return boat_position(progress, total)
	if t < m[1]:
		return point_along(land, (t - m[0]) / (m[1] - m[0]))
	if t < m[2]:
		return land[land.size() - 1]
	return point_along(land, 1.0 - (t - m[2]) / (m[3] - m[2]))


## True while the pirates work at the end of their route.
func crew_working(progress: int, total: int) -> bool:
	var t: float = _t(progress, total)
	var m: Array[float] = _marks()
	return t >= m[1] and t < m[2]
