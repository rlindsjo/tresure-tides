class_name ScriptedVoyage
extends RefCounted
## (M2d: wrecks and treasure are worked from their stop cells, open sea one boat
## step from the shore; the "crates" at (16,1) and (28,15) are beach-crate stop
## cells, fetched while the ship waits there, and the other two are fish points,
## taken by sailing over. The dig from (28,3) is 2 land tiles inland.)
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
		out.append(_sail(id, 120, _mirror(Vector2i(6, 9), q)))    # wreck, then salvage
		out.append(_sail(id, 300, home))                          # bank
		out.append(_sail(id, 500, _mirror(Vector2i(16, 1), q)))   # crate
		out.append(_claim(id, 650, q * 3))                        # own harbour island
		out.append(_sail(id, 900, _mirror(Vector2i(12, 18), q)))  # crate far away
		if q == 2:
			out.append(_cancel(id, 940))                          # stop mid-sea
			out.append(_sail(id, 1000, _mirror(Vector2i(28, 15), q)))
		out.append(_claim(id, 1100, q * 3 + 1))                   # second island
		if q == 0:
			out.append(_sail(id, 1500, _mirror(Vector2i(28, 3), q)))  # treasure, then dig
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
		var wreck: Vector2i = _nearest_wreck(map, home)
		var spot: Vector2i = _by_distance(_access_tiles(map), wreck)[0]
		var islands: Array[int] = _harbour_ids_by_distance(map, home)
		first_island.append(islands[0])
		out.append(_sail(id, 0, crates[0], count))
		out.append(_sail(id, 600, wreck, count))
		out.append(_sail(id, 1300, spot, count))
		out.append(_sail(id, 2000, home, count))
		out.append(_claim(id, 2500, islands[0], count))
		var beach: Array[Vector2i] = _by_distance(_beach_landings(map), home)
		# A beach crate is fetched while the ship waits on its landing cell.
		out.append(_sail(id, 3200, beach[0] if not beach.is_empty() else crates[1], count))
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


static func _beach_landings(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for site: BeachCrateSite in map.beach_crates:
		out.append(site.landing)
	return out


static func _access_tiles(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for site: TreasureSite in map.treasure_spots:
		out.append(site.access)
	return out


static func _nearest_wreck(map: SeaMap, home: Vector2i) -> Vector2i:
	var pieces: Array[Vector2i] = []
	var all: Array[Vector2i] = []
	for w: WreckSite in map.wrecks:
		all.append(w.landing)
		if w.map_piece:
			pieces.append(w.landing)
	return _by_distance(pieces if not pieces.is_empty() else all, home)[0]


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
