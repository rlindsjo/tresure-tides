extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const DOCK_A: Vector2i = Vector2i(1, 2)
const DOCK_B: Vector2i = Vector2i(18, 10)
const DOCK_C: Vector2i = Vector2i(18, 0)
const HARBOUR_TILE: Vector2i = Vector2i(8, 4)
const HARBOUR_DOCK: Vector2i = Vector2i(8, 5)
const PLAIN_TILE: Vector2i = Vector2i(14, 6)
const TREASURE_ACCESS: Vector2i = Vector2i(14, 7)


## 20x12 sea. Captain ids are 1, 2, 3 (slots 0, 1, 2). Everything revealed.
## Land: home island of captain 1 at (1,1); harbour island 7 at (8,4);
## plain island 9 at (14,6) with treasure spot 5 buried on it.
func _state() -> VoyageState:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(20, 12),
		[DOCK_A, DOCK_B, DOCK_C] as Array[Vector2i])
	m.set_kind(Vector2i(1, 1), TileKind.Kind.SAND)
	m.set_kind(HARBOUR_TILE, TileKind.Kind.GRASS)
	m.set_kind(PLAIN_TILE, TileKind.Kind.GRASS)
	m.islands = [SimHelpers.harbour(7, HARBOUR_TILE, HARBOUR_DOCK)] as Array[IslandSite]
	var plain := IslandSite.new()
	plain.id = 9
	plain.tiles = [PLAIN_TILE] as Array[Vector2i]
	m.islands.append(plain)
	m.treasure_spots = [SimHelpers.treasure_site(5, PLAIN_TILE, TREASURE_ACCESS)] \
		as Array[TreasureSite]
	var v: Voyage = Voyage.create(m, 1, 60.0, [SLOOP, SLOOP, SLOOP] as Array[int])
	var s: VoyageState = v.get_state()
	for c: Captain in s.captains:
		c.fog.fill(1)
	return s


## Picks for the captain's first ship.
func _pick(s: VoyageState, captain_id: int, cell: Vector2i) -> Command:
	var ship: Ship = s.first_ship_of(captain_id)
	return OrderPicker.pick(s, captain_id, ship.id if ship != null else -1, cell)


func _land(s: VoyageState, cell: Vector2i) -> void:
	s.map.set_kind(cell, TileKind.Kind.ROCK)


func _assert_sail(cmd: Command, target: Vector2i) -> void:
	assert_true(cmd is SailToCommand, "expected a SailToCommand")
	if cmd is SailToCommand:
		assert_eq((cmd as SailToCommand).target, target)


func _assert_work(cmd: Command, kind: String, id: int) -> void:
	assert_true(cmd is WorkSiteCommand, "expected a WorkSiteCommand")
	if cmd is WorkSiteCommand:
		assert_eq([(cmd as WorkSiteCommand).site_kind, (cmd as WorkSiteCommand).site_id], [kind, id])


func test_out_of_bounds_cells_give_no_order() -> void:
	var s: VoyageState = _state()
	for c: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(20, 0), Vector2i(0, 12),
			Vector2i(-5, -5), Vector2i(20, 12)]:
		assert_null(_pick(s, 1, c), str(c))


func test_unknown_captain_gives_no_order() -> void:
	assert_null(_pick(_state(), 99, Vector2i(5, 5)))


func test_tap_on_revealed_sea_sails_there() -> void:
	_assert_sail(_pick(_state(), 1, Vector2i(5, 7)), Vector2i(5, 7))


func test_tap_on_sea_in_every_map_corner_sails_there() -> void:
	var s: VoyageState = _state()
	for c: Vector2i in [Vector2i(19, 0), Vector2i(0, 11), Vector2i(19, 11)]:
		_assert_sail(_pick(s, 1, c), c)


func test_command_carries_captain_id_and_current_tick() -> void:
	var s: VoyageState = _state()
	s.tick = 42
	var cmd: Command = _pick(s, 2, Vector2i(5, 7))
	assert_eq(cmd.captain_id, 2)
	assert_eq(cmd.tick, 42)
	var claim: Command = _pick(s, 3, HARBOUR_TILE)
	assert_eq(claim.captain_id, 3)
	assert_eq(claim.tick, 42)


func test_tap_on_sea_with_crate_or_wreck_sails_there() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(10, 6),
		[Vector2i(0, 0), Vector2i(9, 5)] as Array[Vector2i])
	m.crate_points = [Vector2i(4, 3)] as Array[Vector2i]
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(6, 2), [] as Array[String])] \
		as Array[WreckSite]
	var s: VoyageState = Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int]).get_state()
	s.get_captain(1).fog.fill(1)
	_assert_sail(_pick(s, 1, Vector2i(4, 3)), Vector2i(4, 3))
	_assert_sail(_pick(s, 1, Vector2i(6, 2)), Vector2i(6, 2))


func test_tap_on_unrevealed_sea_sails_there() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(0)
	_assert_sail(_pick(s, 1, Vector2i(10, 10)), Vector2i(10, 10))


func test_tap_on_unrevealed_harbour_island_sails_to_nearest_sea_instead_of_claiming() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(0)
	var cmd: Command = _pick(s, 1, HARBOUR_TILE)
	assert_false(cmd is ClaimCommand)
	# The nearest open cell is the harbour dock (the buffer closes the neighbours).
	_assert_sail(cmd, Vector2i(8, 5))


func test_known_treasure_under_fog_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	s.get_captain(1).fog.fill(0)
	_assert_work(_pick(s, 1, PLAIN_TILE), "treasure", 5)


func test_unknown_treasure_under_fog_still_sails_to_nearest_sea() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(0)
	_assert_sail(_pick(s, 1, PLAIN_TILE), Vector2i(14, 4))


func test_tap_on_unrevealed_own_home_island_land_away_from_the_port_uses_nearest_sea() -> void:
	var s: VoyageState = _state()
	_land(s, Vector2i(3, 3))
	s.get_captain(1).fog.fill(0)
	_assert_sail(_pick(s, 1, Vector2i(3, 3)), Vector2i(3, 1))


func test_revealed_unclaimed_harbour_island_gives_a_claim() -> void:
	var cmd: Command = _pick(_state(), 1, HARBOUR_TILE)
	assert_true(cmd is ClaimCommand)
	assert_eq((cmd as ClaimCommand).island_id, 7)


func test_harbour_island_owned_by_the_captain_sails_to_its_dock() -> void:
	var s: VoyageState = _state()
	s.get_claim(7).owner = 1
	_assert_sail(_pick(s, 1, HARBOUR_TILE), HARBOUR_DOCK)


func test_harbour_island_claimed_by_a_rival_gives_a_claim_to_take_it() -> void:
	var s: VoyageState = _state()
	s.get_claim(7).owner = 2
	var cmd: Command = _pick(s, 1, HARBOUR_TILE)
	assert_true(cmd is ClaimCommand)
	assert_eq((cmd as ClaimCommand).island_id, 7)


func test_every_tile_of_a_multi_tile_harbour_island_claims_it() -> void:
	var s: VoyageState = _state()
	s.map.set_kind(Vector2i(9, 4), TileKind.Kind.GRASS)
	s.map.get_island(7).tiles.append(Vector2i(9, 4))
	var cmd: Command = _pick(s, 1, Vector2i(9, 4))
	assert_true(cmd is ClaimCommand)
	assert_eq((cmd as ClaimCommand).island_id, 7)


func test_known_undug_treasure_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	_assert_work(_pick(s, 1, PLAIN_TILE), "treasure", 5)


func test_unknown_treasure_land_sails_to_nearest_sea_not_a_work_order() -> void:
	var s: VoyageState = _state()
	_assert_sail(_pick(s, 1, PLAIN_TILE), Vector2i(14, 4))


func test_treasure_known_only_to_a_rival_is_not_used() -> void:
	var s: VoyageState = _state()
	s.get_captain(2).known_treasure = [5] as Array[int]
	_assert_sail(_pick(s, 1, PLAIN_TILE), Vector2i(14, 4))


func test_dug_treasure_sails_to_nearest_sea_instead_of_the_access_cell() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	s.get_treasure(5).dug = true
	_assert_sail(_pick(s, 1, PLAIN_TILE), Vector2i(14, 4))


func test_known_treasure_on_a_harbour_island_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	s.map.set_kind(Vector2i(9, 4), TileKind.Kind.GRASS)
	s.map.get_island(7).tiles.append(Vector2i(9, 4))
	s.treasure = [TreasureSpot.from_site(SimHelpers.treasure_site(6, HARBOUR_TILE, HARBOUR_DOCK))] \
		as Array[TreasureSpot]
	s.get_captain(1).known_treasure = [6] as Array[int]
	_assert_work(_pick(s, 1, HARBOUR_TILE), "treasure", 6)
	# Another tile of the same island still claims it.
	var other: Command = _pick(s, 1, Vector2i(9, 4))
	assert_true(other is ClaimCommand)
	# Unknown spot: claim.
	s.get_captain(1).known_treasure = [] as Array[int]
	assert_true(_pick(s, 1, HARBOUR_TILE) is ClaimCommand)
	# Known but dug: claim.
	s.get_captain(1).known_treasure = [6] as Array[int]
	s.get_treasure(6).dug = true
	assert_true(_pick(s, 1, HARBOUR_TILE) is ClaimCommand)


func test_island_tile_near_own_home_dock_is_not_a_home_island() -> void:
	var s: VoyageState = _state()
	var plain := IslandSite.new()
	plain.id = 20
	plain.tiles = [Vector2i(3, 3)] as Array[Vector2i]
	s.map.islands.append(plain)
	_land(s, Vector2i(3, 3))
	# Chebyshev 2 from DOCK_A, but it is an island: nearest sea, not the dock.
	_assert_sail(_pick(s, 1, Vector2i(3, 3)), Vector2i(3, 1))


func test_tap_on_own_home_dock_and_each_neighbour_sails_home() -> void:
	var s: VoyageState = _state()
	_land(s, Vector2i(2, 2))
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = DOCK_A + Vector2i(dx, dy)
			_assert_sail(_pick(s, 1, cell), DOCK_A)


func test_home_island_tile_two_away_from_the_dock_sails_to_nearest_sea() -> void:
	var s: VoyageState = _state()
	_land(s, Vector2i(3, 2))
	_assert_sail(_pick(s, 1, Vector2i(3, 2)), Vector2i(3, 0))


func test_rival_home_dock_is_not_the_captains_home() -> void:
	var s: VoyageState = _state()
	_assert_sail(_pick(s, 1, DOCK_B), DOCK_B)
	_assert_sail(_pick(s, 2, DOCK_B), DOCK_B)
	_land(s, Vector2i(17, 10))
	_assert_sail(_pick(s, 1, Vector2i(17, 10)), DOCK_B)
	_assert_sail(_pick(s, 2, Vector2i(17, 10)), DOCK_B)


func test_slot_zero_home_island_taps_go_home_only_at_the_port() -> void:
	for seed: int in [14, 3, 21]:
		var map: SeaMap = MapGenerator.generate(seed, 4)
		var s: VoyageState = Voyage.create(map, seed, 60.0, [SLOOP, SLOOP, SLOOP, SLOOP] as Array[int]).get_state()
		for c: Captain in s.captains:
			c.fog.fill(1)
		var own: Captain = s.captains[0]
		var port_taps: int = 0
		for y: int in map.height:
			for x: int in map.width:
				var cell := Vector2i(x, y)
				var cmd: Command = _pick(s, own.id, cell)
				var home: bool = cmd is SailToCommand and (cmd as SailToCommand).target == own.home_dock
				var near: bool = maxi(absi(x - own.home_dock.x), absi(y - own.home_dock.y)) <= OrderPicker.HOME_PORT_TAP_SLOP
				if near:
					port_taps += 1
				if near:
					assert_true(home, "seed %d cell %s" % [seed, cell])
				elif home:
					# Elsewhere it only happens when the dock is the nearest open cell to a closed cell.
					assert_false(Passability.is_open(map, cell), "seed %d cell %s" % [seed, cell])
					assert_eq(Passability.nearest_open(map, cell, OrderPicker.NEAREST_SEA_RANGE), own.home_dock)
		assert_eq(port_taps, 9)


func test_other_land_sails_to_the_nearest_sea_cell() -> void:
	var s: VoyageState = _state()
	for x: int in range(6, 11):
		for y: int in range(7, 10):
			_land(s, Vector2i(x, y))
	# Centre of a 5x3 block: the buffer closes y=6 and y=10; open cells are 3 away above
	# (y=5, here the harbour dock) and below (y=11); upper wins the tie.
	_assert_sail(_pick(s, 1, Vector2i(8, 8)), Vector2i(8, 5))


func test_nearest_sea_prefers_orthogonal_over_diagonal_neighbours() -> void:
	var s: VoyageState = _state()
	# A land cell with sea only at the corners and one orthogonal neighbour.
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			_land(s, Vector2i(10 + dx, 8 + dy))
	s.map.set_kind(Vector2i(11, 8), TileKind.Kind.SEA)
	s.map.set_kind(Vector2i(9, 7), TileKind.Kind.SEA)
	# Buffer: the sea cells inside the block are not open; the nearest open cell is outside it.
	_assert_sail(_pick(s, 1, Vector2i(10, 8)), Vector2i(8, 6))


func test_nearest_sea_ties_go_to_lower_y_then_lower_x() -> void:
	var s: VoyageState = _state()
	# Four open cells two tiles away (squared distance 4): the northern one wins.
	_land(s, Vector2i(10, 8))
	_assert_sail(_pick(s, 1, Vector2i(10, 8)), Vector2i(10, 6))
	# Without the north one (closed by land at (10,7)), the west one (same y as east, lower x) wins.
	_land(s, Vector2i(10, 7))
	_assert_sail(_pick(s, 1, Vector2i(10, 8)), Vector2i(8, 8))


func test_nearest_sea_diagonal_tie_goes_to_lower_y_then_lower_x() -> void:
	var s: VoyageState = _state()
	# Only the four diagonal neighbours are sea.
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			_land(s, Vector2i(10 + dx, 8 + dy))
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if absi(dx) == 2 or absi(dy) == 2:
				_land(s, Vector2i(10 + dx, 8 + dy))
	for c: Vector2i in [Vector2i(9, 7), Vector2i(11, 7), Vector2i(9, 9), Vector2i(11, 9)]:
		s.map.set_kind(c, TileKind.Kind.SEA)
	# Those diagonal cells touch land so are closed; the nearest open cell is the harbour dock.
	_assert_sail(_pick(s, 1, Vector2i(10, 8)), Vector2i(8, 5))


func test_nearest_sea_off_the_straight_line_is_found_within_the_square() -> void:
	var s: VoyageState = _state()
	for y: int in range(2, 11):
		_land(s, Vector2i(14, y))
	for x: int in range(11, 18):
		for y: int in range(7, 10):
			_land(s, Vector2i(x, y))
	# From (14,8) the nearest open cell is (12,5) (dx -2, dy -3), off the straight line.
	_assert_sail(_pick(s, 1, Vector2i(14, 8)), Vector2i(12, 5))


func test_nearest_sea_beyond_five_tiles_gives_no_order() -> void:
	var s: VoyageState = _state()
	for x: int in range(5, 16):
		for y: int in range(0, 12):
			_land(s, Vector2i(x, y))
	assert_null(_pick(s, 1, Vector2i(10, 5)))
	assert_null(_pick(s, 1, Vector2i(9, 5)))


func test_nearest_sea_exactly_five_tiles_away_is_accepted() -> void:
	var s: VoyageState = _state()
	for x: int in range(5, 16):
		for y: int in range(0, 12):
			_land(s, Vector2i(x, y))
	# (8,5): the open column x=3 is dx=-5 (x=4 touches land). Boundary accepted.
	_assert_sail(_pick(s, 1, Vector2i(8, 5)), Vector2i(3, 5))
	assert_null(_pick(s, 1, Vector2i(9, 5)))


func test_land_at_map_corner_looks_only_at_cells_on_the_map() -> void:
	var s: VoyageState = _state()
	# Captain 2 views, so the corner land is not its home island.
	_land(s, Vector2i(0, 0))
	_assert_sail(_pick(s, 2, Vector2i(0, 0)), DOCK_A)
	_land(s, Vector2i(19, 11))
	_assert_sail(_pick(s, 1, Vector2i(19, 11)), DOCK_B)
	_land(s, Vector2i(19, 0))
	_assert_sail(_pick(s, 1, Vector2i(19, 0)), Vector2i(18, 0))


func test_land_on_map_edge_does_not_pick_off_map_cells() -> void:
	var s: VoyageState = _state()
	for y: int in range(8, 12):
		_land(s, Vector2i(0, y))
	_land(s, Vector2i(1, 10))
	# Nearest open cell to (0,10) is (2,8); no off-map cell is ever picked.
	_assert_sail(_pick(s, 1, Vector2i(0, 10)), Vector2i(2, 8))


func test_port_slop_land_cell_still_sails_home_under_fog() -> void:
	var s: VoyageState = _state()
	_land(s, Vector2i(2, 3))
	s.get_captain(1).fog.fill(0)
	_assert_sail(_pick(s, 1, Vector2i(2, 3)), DOCK_A)


func test_pick_tags_the_command_with_the_ship_id() -> void:
	var s: VoyageState = _state()
	var cmd: Command = OrderPicker.pick(s, 2, 5, Vector2i(5, 7))
	assert_eq((cmd as SailToCommand).ship_id, 5)
	assert_eq(cmd.captain_id, 2)
	var claim: Command = OrderPicker.pick(s, 3, 6, HARBOUR_TILE)
	assert_eq((claim as ClaimCommand).ship_id, 6)


func test_pick_for_another_captains_ship_gives_no_order() -> void:
	var s: VoyageState = _state()
	assert_null(OrderPicker.pick(s, 1, 5, Vector2i(5, 7)))


func test_pick_for_an_unknown_ship_gives_no_order() -> void:
	assert_null(OrderPicker.pick(_state(), 1, 99, Vector2i(5, 7)))


# --- Loot tap targets ---

const LOOT_TILE: Vector2i = Vector2i(5, 7)
const LOOT_LANDING: Vector2i = Vector2i(5, 8)


func _add_wreck(s: VoyageState, tile: Vector2i, landing: Vector2i) -> void:
	var w: Wreck = Wreck.from_site(SimHelpers.wreck_site(1, tile, ["wood"] as Array[String], 0,
		false, landing))
	s.wrecks.append(w)


func _add_crate(s: VoyageState, tile: Vector2i, landing: Vector2i) -> Crate:
	var c := Crate.new()
	c.id = 50
	c.tile = tile
	c.landing = landing
	c.kind = "wood"
	s.crates.append(c)
	return c


func test_tap_beach_crate_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_crate(s, LOOT_TILE, LOOT_LANDING)
	_assert_work(_pick(s, 1, LOOT_TILE), "crate", 50)


func test_tap_wreck_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_wreck(s, LOOT_TILE, Vector2i(6, 7))
	_assert_work(_pick(s, 1, LOOT_TILE), "wreck", 1)


func test_tap_inland_treasure_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	var spot: TreasureSpot = s.treasure[0]
	spot.beach = Vector2i(13, 6)
	_land(s, spot.beach)
	_assert_work(_pick(s, 1, PLAIN_TILE), "treasure", 5)


func test_tap_treasure_beach_gives_a_work_order() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	var spot: TreasureSpot = s.treasure[0]
	spot.beach = Vector2i(13, 6)
	_land(s, spot.beach)
	_assert_work(_pick(s, 1, spot.beach), "treasure", 5)


func test_treasure_beats_wreck_beats_crate_when_cells_overlap() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	_add_wreck(s, PLAIN_TILE, Vector2i(15, 6))
	_add_crate(s, PLAIN_TILE, Vector2i(13, 6))
	_assert_work(_pick(s, 1, PLAIN_TILE), "treasure", 5)
	s.treasure[0].dug = true
	_assert_work(_pick(s, 1, PLAIN_TILE), "wreck", 1)
	s.wrecks.clear()
	_assert_work(_pick(s, 1, PLAIN_TILE), "crate", 50)


func test_picker_tap_on_loot_sends_work_site_order_close_or_far() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_wreck(s, LOOT_TILE, Vector2i(6, 7))
	var ship: Ship = s.first_ship_of(1)
	ship.position = Vector2(5.5, 9.5)  # 2 tiles from the island: close
	_assert_work(_pick(s, 1, LOOT_TILE), "wreck", 1)
	ship.position = Vector2(19.5, 0.5)  # more than 8 tiles away: far
	_assert_work(_pick(s, 1, LOOT_TILE), "wreck", 1)


func test_picker_tap_on_water_near_loot_is_a_plain_sail_to() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_wreck(s, LOOT_TILE, Vector2i(6, 7))
	s.first_ship_of(1).position = Vector2(5.5, 9.5)
	_assert_sail(_pick(s, 1, Vector2i(5, 10)), Vector2i(5, 10))
	assert_true(Passability.is_open(s.map, Vector2i(8, 9)))
	_assert_sail(_pick(s, 1, Vector2i(8, 9)), Vector2i(8, 9))


func test_picker_unrevealed_wreck_is_not_a_site() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_wreck(s, LOOT_TILE, Vector2i(6, 7))
	s.get_captain(1).fog.fill(0)
	assert_false(_pick(s, 1, LOOT_TILE) is WorkSiteCommand)


func test_picker_fish_is_still_a_sail_to() -> void:
	var s: VoyageState = _state()
	var fish := Crate.new()
	fish.id = 60
	fish.tile = Vector2i(10, 9)
	fish.landing = fish.tile
	fish.kind = "fish"
	s.crates.append(fish)
	_assert_sail(_pick(s, 1, fish.tile), fish.tile)


func test_tap_respawning_crate_falls_through_to_nearest_sea() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	var c: Crate = _add_crate(s, LOOT_TILE, Vector2i(5, 9))
	c.respawn_at = 500
	_assert_sail(_pick(s, 1, LOOT_TILE), Vector2i(5, 5))


func test_tap_hidden_wreck_or_crate_does_not_reveal_it() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_land(s, Vector2i(10, 1))
	_add_wreck(s, LOOT_TILE, Vector2i(6, 7))
	_add_crate(s, Vector2i(10, 1), Vector2i(10, 3))
	s.get_captain(1).fog.fill(0)
	_assert_sail(_pick(s, 1, LOOT_TILE), Vector2i(5, 5))
	_assert_sail(_pick(s, 1, Vector2i(10, 1)), Vector2i(8, 1))
	assert_false(_pick(s, 1, LOOT_TILE) is WorkSiteCommand, "no hidden loot is revealed")


func test_known_treasure_under_fog_still_works() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).known_treasure = [5] as Array[int]
	s.treasure[0].beach = Vector2i(13, 6)
	_land(s, Vector2i(13, 6))
	s.get_captain(1).fog.fill(0)
	_assert_work(_pick(s, 1, PLAIN_TILE), "treasure", 5)
	_assert_work(_pick(s, 1, Vector2i(13, 6)), "treasure", 5)


func test_tap_for_another_captains_ship_gives_no_order() -> void:
	var s: VoyageState = _state()
	_land(s, LOOT_TILE)
	_add_crate(s, LOOT_TILE, LOOT_LANDING)
	assert_null(OrderPicker.pick(s, 1, 5, LOOT_TILE))
