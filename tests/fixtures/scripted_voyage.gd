class_name ScriptedVoyage
extends RefCounted
## (M2e: wrecks, wood crates and treasure are worked by WorkSiteCommand orders;
## the stop cells (6,9), (16,1), (28,15) and (28,3) are the sites' reference
## stops, and a ship that is close picks its own. The other two "crates" are fish
## points, taken by sailing over. The dig from (28,3) is 2 land tiles inland.)
## A scripted 4-captain voyage on ValidMapBuilder's map, shared by the
## determinism test and tools/record_replay.gd. Every captain runs the same
## plan mirrored into its own quadrant (slot order = ValidMapBuilder's): crates,
## a wreck, banking at home, harbour island claims, a re-order, a cancel, and a
## late rival claim. Captains 1 and 2 hold map pieces, so captain 1 digs
## treasure. At the end captains 1 and 4 (both sloops) fight over the same crate
## point and the same island, so the lower-id-first tie rules are exercised:
## both wait on the crate tile and take it on the tick it respawns, then both
## start a claim on the same tick and finish it on the same tick.

const SIM_SEED: int = 4242
const DURATION_SECONDS: float = 200.0
const SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.BRIGANTINE,
	ShipClass.Kind.GALLEON, ShipClass.Kind.SLOOP]


## Crate ids: the 8 fish points come first, then the beach crates in map order.
const BEACH_CRATE_BASE: int = 8
const CONTESTED_CRATE: Vector2i = Vector2i(12, 18)
## Island 3 is captain 2's harbour island (its dock is mirrored into quadrant 1).
const CONTESTED_ISLAND: int = 3
const CONTESTED_ISLAND_DOCK: Vector2i = Vector2i(54, 5)


static func commands() -> Array[Command]:
	var out: Array[Command] = []
	for q: int in 4:
		var id: int = q + 1
		var home: Vector2i = _mirror(Vector2i(1, 1), q)
		out.append(_sail(id, 0, _mirror(Vector2i(4, 8), q)))      # crate
		# Re-order before arriving at the first crate? Slot 3 changes its mind.
		if q == 3:
			out.append(_sail(id, 10, _mirror(Vector2i(6, 9), q)))
		out.append(_work(id, 120, WorkSiteCommand.KIND_WRECK, q * 2))  # wreck, salvage
		out.append(_sail(id, 300, home))                          # bank
		out.append(_work(id, 500, WorkSiteCommand.KIND_CRATE, BEACH_CRATE_BASE + q * 2))
		out.append(_claim(id, 650, q * 3))                        # own harbour island
		out.append(_sail(id, 900, _mirror(Vector2i(12, 18), q)))  # crate far away
		if q == 2:
			out.append(_cancel(id, 940))                          # stop mid-sea
			out.append(_work(id, 1000, WorkSiteCommand.KIND_CRATE, BEACH_CRATE_BASE + q * 2 + 1))
		out.append(_claim(id, 1100, q * 3 + 1))                   # second island
		if q == 0:
			out.append(_work(id, 1500, WorkSiteCommand.KIND_TREASURE, q))  # treasure, dig
		out.append(_sail(id, 1800, home))                         # bank again
	# Contention: both sloops park on one crate point (collected, then contested
	# when it respawns), then both claim captain 2's island together.
	for id: int in [1, 4]:
		out.append(_sail(id, 2200, CONTESTED_CRATE))
		out.append(_sail(id, 2950, CONTESTED_ISLAND_DOCK))
		out.append(_claim(id, 3350, CONTESTED_ISLAND))
		out.append(_sail(id, 3600, _mirror(Vector2i(1, 1), 0 if id == 1 else 3)))
	# Rival raids: captain 2 takes captain 1's island late, captain 1 retakes it.
	out.append(_claim(2, 1500, 0))
	out.append(_claim(1, 2100, 0))
	return out


static func _mirror(c: Vector2i, quadrant: int) -> Vector2i:
	var x: int = c.x
	var y: int = c.y
	if quadrant == 1 or quadrant == 2:
		x = ValidMapBuilder.WIDTH - 1 - x
	if quadrant == 2 or quadrant == 3:
		y = ValidMapBuilder.HEIGHT - 1 - y
	return Vector2i(x, y)


## Starting ships are allocated after the captains, in slot order, so captain n's
## ship is n + captain count.
static func _ship_of(captain_id: int, captain_count: int) -> int:
	return captain_id + captain_count


static func _sail(captain_id: int, tick: int, target: Vector2i, captain_count: int = 4) -> Command:
	var c := SailToCommand.new()
	c.captain_id = captain_id
	c.ship_id = _ship_of(captain_id, captain_count)
	c.tick = tick
	c.target = target
	return c


static func _work(captain_id: int, tick: int, kind: String, site_id: int,
		captain_count: int = 4) -> Command:
	var c := WorkSiteCommand.new()
	c.captain_id = captain_id
	c.ship_id = _ship_of(captain_id, captain_count)
	c.tick = tick
	c.site_kind = kind
	c.site_id = site_id
	return c


static func _claim(captain_id: int, tick: int, island_id: int, captain_count: int = 4) -> Command:
	var c := ClaimCommand.new()
	c.captain_id = captain_id
	c.ship_id = _ship_of(captain_id, captain_count)
	c.tick = tick
	c.island_id = island_id
	return c


static func _cancel(captain_id: int, tick: int, captain_count: int = 4) -> Command:
	var c := CancelCommand.new()
	c.captain_id = captain_id
	c.ship_id = _ship_of(captain_id, captain_count)
	c.tick = tick
	return c


## Command list for any generated map, written against its site data: each
## captain in turn takes its nearest crate, the nearest map-piece wreck (else
## nearest wreck), the treasure spot nearest to that wreck, banks at home, claims
## its nearest harbour island, takes another crate, is cancelled mid-sea, banks
## again, and finally the next captain raids that island. Stages are 600 to 700
## ticks apart so even a galleon arrives before the next order.
const GENERATED_DURATION_SECONDS: float = 260.0
const GENERATED_MAP_SEED: int = 14
const GENERATED_SIM_SEED: int = 5
const GENERATED_CAPTAINS: int = 4
const GENERATED_SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.BRIGANTINE,
	ShipClass.Kind.GALLEON, ShipClass.Kind.SLOOP]


static func generated_commands(map: SeaMap) -> Array[Command]:
	var out: Array[Command] = []
	var count: int = map.home_docks.size()
	var first_island: Array[int] = []
	for slot: int in count:
		var id: int = slot + 1  # captain ids follow slots (allocated from 1)
		var home: Vector2i = map.home_docks[slot]
		var crates: Array[Vector2i] = _by_distance(map.crate_points, home)
		var wreck: WreckSite = _nearest_wreck(map, home)
		var spot: TreasureSite = _nearest_spot(map, wreck.landing)
		var islands: Array[int] = _harbour_ids_by_distance(map, home)
		first_island.append(islands[0])
		out.append(_sail(id, 0, crates[0], count))
		out.append(_work(id, 600, WorkSiteCommand.KIND_WRECK, wreck.id, count))
		out.append(_work(id, 1300, WorkSiteCommand.KIND_TREASURE, spot.id, count))
		out.append(_sail(id, 2000, home, count))
		out.append(_claim(id, 2500, islands[0], count))
		var beach: int = _nearest_beach_crate(map, home)
		if beach >= 0:
			out.append(_work(id, 3200, WorkSiteCommand.KIND_CRATE, beach, count))
		else:
			out.append(_sail(id, 3200, crates[1], count))
		out.append(_cancel(id, 3400, count))
		out.append(_sail(id, 3600, home, count))
	for slot: int in count:  # raids: captain n takes captain n+1's first island
		var rival: int = (slot + 1) % count
		out.append(_claim(slot + 1, 4300, first_island[rival], count))
	return out


static func _by_distance(cells: Array[Vector2i], from: Vector2i) -> Array[Vector2i]:
	var sorted: Array[Vector2i] = cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: float = Vector2(a - from).length_squared()
		var db: float = Vector2(b - from).length_squared()
		return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	return sorted


## The crate id (fish points first, then beach crates in map order) of the beach
## crate whose landing is nearest `home`; -1 if the map has none.
static func _nearest_beach_crate(map: SeaMap, home: Vector2i) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in map.beach_crates.size():
		var d: float = Vector2(map.beach_crates[i].landing - home).length_squared()
		if d < best_d:
			best_d = d
			best = map.crate_points.size() + i
	return best


static func _nearest_spot(map: SeaMap, from: Vector2i) -> TreasureSite:
	var best: TreasureSite = null
	var best_d: float = INF
	for site: TreasureSite in map.treasure_spots:
		var d: float = Vector2(site.access - from).length_squared()
		if d < best_d:
			best_d = d
			best = site
	return best


static func _nearest_wreck(map: SeaMap, home: Vector2i) -> WreckSite:
	var best: WreckSite = null
	var best_d: float = INF
	for pieces_only: bool in [true, false]:
		for w: WreckSite in map.wrecks:
			if pieces_only and not w.map_piece:
				continue
			var d: float = Vector2(w.landing - home).length_squared()
			if d < best_d:
				best_d = d
				best = w
		if best != null:
			break
	return best


static func _harbour_ids_by_distance(map: SeaMap, home: Vector2i) -> Array[int]:
	var harbours: Array[IslandSite] = []
	for island: IslandSite in map.islands:
		if island.harbour:
			harbours.append(island)
	harbours.sort_custom(func(a: IslandSite, b: IslandSite) -> bool:
		var da: float = Vector2(a.dock - home).length_squared()
		var db: float = Vector2(b.dock - home).length_squared()
		return da < db or (da == db and a.id < b.id))
	var ids: Array[int] = []
	for island: IslandSite in harbours:
		ids.append(island.id)
	return ids
