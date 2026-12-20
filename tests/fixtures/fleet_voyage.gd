class_name FleetVoyage
extends RefCounted
## The M2b fleet voyage on a generated map: the player (captain 1) salvages and
## digs to 10 or more gold, claims its nearest harbour island, buys a sloop
## there, orders both ships to different crates, and the new ship banks at
## home. Rivals get no commands. Shared by tests/unit/sim/test_replays.gd and
## tools/record_replay.gd (--fleet); the commands are written against the
## map's site data, with stage ticks derived from sea distances. Wrecks and the
## treasure are worked by WorkSiteCommand orders (M2e); each stage allows the
## longest work any beaching choice can take; the two crate orders at the end go
## to fish points, which are taken by sailing over.

const MAP_SEED: int = 85
const SIM_SEED: int = 5
const CAPTAINS: int = 4
const SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
	ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
const PLAYER: int = 1
## Ticks a stage may need beyond sailing: sea routes are longer than the
## straight distance, so travel is padded.
const TRAVEL_PADDING: float = 1.35
## Crates nearer than this (sea tiles) to the new ship's dock are skipped.
const MIN_CRATE_DISTANCE: float = 9.0
const STAGE_MARGIN_TICKS: int = 30
## Longest a wreck or a dig can take whichever beaching cell the planner picks.
const WRECK_TICKS: int = 60 + 2 * MapRules.MAX_BOAT_TILES * SimConstants.ROW_TICKS_PER_TILE
const DIG_TICKS: int = 60 + 2 * MapRules.TREASURE_MAX_WALK * SimConstants.WALK_TICKS_PER_TILE \
		+ 2 * MapRules.MAX_BOAT_TILES * SimConstants.ROW_TICKS_PER_TILE
## The last command, then the new ship's trip to a crate and home.
const TAIL_SECONDS: float = 60.0

## Filled by commands(): the ticks of the key moments, for the capture and tests.
var buy_tick: int = 0
var order_tick: int = 0
var duration_seconds: float = 0.0


## Ship ids follow all captain ids, so the player's first ship and the ship it
## buys have these ids.
static func first_ship_id() -> int:
	return CAPTAINS + PLAYER


static func bought_ship_id() -> int:
	return 2 * CAPTAINS + 1


## The command list for `map` (empty if the map lacks a needed site). Sets buy_tick, order_tick and duration_seconds.
func commands(map: SeaMap) -> Array[Command]:
	var out: Array[Command] = []
	var home: Vector2i = map.home_docks[PLAYER - 1]
	var wreck_a: WreckSite = _nearest_wreck(map, home, true, [])
	if wreck_a == null or map.treasure_spots.is_empty():
		return out
	var spot: TreasureSite = _revealed_spot(map, wreck_a.landing)
	var needed: int = maxi(1, FleetRules.SHIP_PRICE - wreck_a.gold - SalvageSystem.TREASURE_GOLD)
	var wreck_b: WreckSite = _nearest_wreck(map, spot.access, false, [wreck_a.id], needed)
	if wreck_b == null:
		return out
	var island: IslandSite = _nearest_harbour(map, wreck_b.landing)
	if island == null or _crates_by_distance(map, island.dock).size() < 2:
		return out
	var tick: int = 0
	var at: Vector2i = home
	for stage: Array in [[WorkSiteCommand.KIND_WRECK, wreck_a.id, wreck_a.landing, WRECK_TICKS],
			[WorkSiteCommand.KIND_TREASURE, spot.id, spot.access, DIG_TICKS],
			[WorkSiteCommand.KIND_WRECK, wreck_b.id, wreck_b.landing, WRECK_TICKS]]:
		out.append(_work(tick, stage[0], stage[1]))
		tick += _travel_ticks(map, at, stage[2]) + int(stage[3]) + STAGE_MARGIN_TICKS
		at = stage[2]
	out.append(_claim(tick, island.id))
	tick += _travel_ticks(map, at, island.dock) + ClaimSystem.CLAIM_TICKS + STAGE_MARGIN_TICKS
	buy_tick = tick
	out.append(_buy(tick))
	var crates: Array[Vector2i] = _crates_by_distance(map, island.dock)
	while crates.size() > 2 and _sea_distance(map, island.dock, crates[0]) < MIN_CRATE_DISTANCE:
		crates.pop_front()  # far enough that both routes are long enough to see
	order_tick = tick + 5
	out.append(_sail(order_tick, crates[0], bought_ship_id()))
	out.append(_sail(order_tick + 1, crates[1], first_ship_id()))
	var back: int = order_tick + _travel_ticks(map, island.dock, crates[0]) + STAGE_MARGIN_TICKS
	out.append(_sail(back, home, bought_ship_id()))
	var end_tick: int = back + _travel_ticks(map, crates[0], home) + int(TAIL_SECONDS * SimConstants.TICKS_PER_SECOND)
	duration_seconds = float(end_tick) / float(SimConstants.TICKS_PER_SECOND)
	return out


func _sea_distance(map: SeaMap, from: Vector2i, to: Vector2i) -> float:
	return DistanceField.from(map, from).distance_to(to)


func _travel_ticks(map: SeaMap, from: Vector2i, to: Vector2i) -> int:
	var field: DistanceField = DistanceField.from(map, from)
	var per_tick: float = ShipClass.speed(ShipClass.Kind.SLOOP) / float(SimConstants.TICKS_PER_SECOND)
	return int(ceilf(field.distance_to(to) * TRAVEL_PADDING / per_tick))


## The nearest wreck with at least `min_gold` gold (and a map piece when
## `piece`), not in `skip`.
func _nearest_wreck(map: SeaMap, from: Vector2i, piece: bool, skip: Array[int], min_gold: int = 1) -> WreckSite:
	var field: DistanceField = DistanceField.from(map, from)
	var best: WreckSite = null
	for w: WreckSite in map.wrecks:
		if skip.has(w.id) or w.gold < min_gold or (piece and not w.map_piece) or not field.is_reachable(w.landing):
			continue
		if best == null or field.distance_to(w.landing) < field.distance_to(best.landing):
			best = w
	return best


## The spot the map piece of a wreck at `origin` reveals (TreasureReveal's rule).
func _revealed_spot(map: SeaMap, origin: Vector2i) -> TreasureSite:
	var field: DistanceField = DistanceField.from(map, origin)
	var best: TreasureSite = null
	for s: TreasureSite in map.treasure_spots:
		if best == null or field.distance_to(s.access) < field.distance_to(best.access):
			best = s
	return best


func _nearest_harbour(map: SeaMap, from: Vector2i) -> IslandSite:
	var field: DistanceField = DistanceField.from(map, from)
	var best: IslandSite = null
	for island: IslandSite in map.islands:
		if island.harbour and field.is_reachable(island.dock) \
				and (best == null or field.distance_to(island.dock) < field.distance_to(best.dock)):
			best = island
	return best


func _crates_by_distance(map: SeaMap, from: Vector2i) -> Array[Vector2i]:
	var field: DistanceField = DistanceField.from(map, from)
	var out: Array[Vector2i] = []
	for c: Vector2i in map.crate_points:
		if field.is_reachable(c):
			out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: float = field.distance_to(a)
		var db: float = field.distance_to(b)
		return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	return out


func _sail(tick: int, target: Vector2i, ship_id: int = first_ship_id()) -> Command:
	var c := SailToCommand.new()
	c.captain_id = PLAYER
	c.ship_id = ship_id
	c.tick = tick
	c.target = target
	return c


func _work(tick: int, kind: String, site_id: int) -> Command:
	var c := WorkSiteCommand.new()
	c.captain_id = PLAYER
	c.ship_id = first_ship_id()
	c.tick = tick
	c.site_kind = kind
	c.site_id = site_id
	return c


func _claim(tick: int, island_id: int) -> Command:
	var c := ClaimCommand.new()
	c.captain_id = PLAYER
	c.ship_id = first_ship_id()
	c.tick = tick
	c.island_id = island_id
	return c


func _buy(tick: int) -> Command:
	var c := BuyShipCommand.new()
	c.captain_id = PLAYER
	c.ship_id = first_ship_id()
	c.tick = tick
	return c
