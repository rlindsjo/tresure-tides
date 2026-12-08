extends GutTest
## Message-in-a-bottle spawn, pickup, expiry and serialisation (spec M4 T3).

const SLOOP: int = ShipClass.Kind.SLOOP
const W: int = 60
const H: int = 21


## Three captains on a 60x21 open sea. Captain 1 at the west dock, 2 at the east
## dock, 3 in the middle of the south edge. `spots` are treasure sites.
func _voyage(spots: Array[TreasureSite] = [] as Array[TreasureSite], seed_value: int = 1) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 10), Vector2i(59, 10), Vector2i(30, 20)]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(W, H), docks)
	m.treasure_spots = spots
	return SimHelpers.quiet(Voyage.create(m, seed_value, 600.0, [SLOOP, SLOOP, SLOOP] as Array[int]))


func _spot() -> Array[TreasureSite]:
	return [SimHelpers.treasure_site(1, Vector2i(20, 3), Vector2i(20, 3))] as Array[TreasureSite]


func _bottle(s: VoyageState, tile: Vector2i, expires: int = 5000) -> Bottle:
	var b := Bottle.new()
	b.id = s.next_bottle_id
	s.next_bottle_id += 1
	b.tile = tile
	b.expires_tick = expires
	s.bottles.append(b)
	return b


## Makes the next spawn due now.
func _due(s: VoyageState) -> void:
	s.next_bottle_tick = s.tick


# --- timing ---

func test_first_spawn_is_due_within_the_jitter_of_the_first_tick() -> void:
	for seed_value: int in 20:
		var s: VoyageState = _voyage(_spot(), seed_value).get_state()
		assert_between(s.next_bottle_tick,
			SimConstants.BOTTLE_FIRST_TICK - SimConstants.BOTTLE_JITTER_TICKS,
			SimConstants.BOTTLE_FIRST_TICK + SimConstants.BOTTLE_JITTER_TICKS)


func test_nothing_spawns_before_the_due_tick_and_one_bottle_on_it() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var due: int = s.next_bottle_tick
	s.tick = due - 1
	var events: Array[GameEvent] = []
	BottleSystem.spawn(s, events)
	assert_eq(s.bottles.size(), 0)
	s.tick = due
	BottleSystem.spawn(s, events)
	assert_eq(s.bottles.size(), 1)
	assert_eq(events.size(), 1)
	assert_eq(events[0].type, BottleSystem.EVENT_BOTTLE_SPAWNED)
	assert_eq(s.bottles[0].expires_tick, due + SimConstants.BOTTLE_LIFETIME_TICKS)
	assert_eq(s.bottles[0].for_captain_id, -1)


func test_interval_is_shorter_while_someone_trails() -> void:
	var even: VoyageState = _voyage().get_state()
	_due(even)
	BottleSystem.spawn(even, [] as Array[GameEvent])
	var gap_even: int = even.next_bottle_tick - even.tick
	var behind: VoyageState = _voyage().get_state()
	behind.trailing = [3] as Array[int]
	_due(behind)
	BottleSystem.spawn(behind, [] as Array[GameEvent])
	var gap_behind: int = behind.next_bottle_tick - behind.tick
	var jitter: int = SimConstants.BOTTLE_JITTER_TICKS
	assert_between(gap_even, SimConstants.BOTTLE_INTERVAL_TICKS - jitter,
		SimConstants.BOTTLE_INTERVAL_TICKS + jitter)
	assert_between(gap_behind, SimConstants.BOTTLE_CATCHUP_INTERVAL_TICKS - jitter,
		SimConstants.BOTTLE_CATCHUP_INTERVAL_TICKS + jitter)


func test_no_spawn_at_the_limit_but_the_next_due_tick_still_moves() -> void:
	var s: VoyageState = _voyage().get_state()
	for i: int in SimConstants.BOTTLE_MAX_ALIVE:
		_bottle(s, Vector2i(10 + i, 3))
	_due(s)
	s.tick = 100
	s.next_bottle_tick = 100
	var events: Array[GameEvent] = []
	BottleSystem.spawn(s, events)
	assert_eq(s.bottles.size(), SimConstants.BOTTLE_MAX_ALIVE)
	assert_eq(events.size(), 0)
	assert_gt(s.next_bottle_tick, 100)


func test_a_bottle_that_expires_frees_the_slot_on_the_same_tick() -> void:
	var s: VoyageState = _voyage().get_state()
	_bottle(s, Vector2i(10, 3), 100)
	_bottle(s, Vector2i(11, 3))
	_bottle(s, Vector2i(12, 3))
	s.tick = 100
	_due(s)
	var events: Array[GameEvent] = []
	BottleSystem.spawn(s, events)
	assert_eq(SimHelpers.of_type(events, BottleSystem.EVENT_BOTTLE_EXPIRED).size(), 1)
	assert_eq(SimHelpers.of_type(events, BottleSystem.EVENT_BOTTLE_SPAWNED).size(), 1)
	assert_eq(s.bottles.size(), 3)


# --- placement ---

func test_ordinary_bottles_are_on_water_and_clear_of_every_home_dock() -> void:
	var s: VoyageState = _voyage().get_state()
	for i: int in 30:
		s.bottles.clear()
		s.tick = 1000 + i
		_due(s)
		BottleSystem.spawn(s, [] as Array[GameEvent])
		var tile: Vector2i = s.bottles[0].tile
		assert_true(Passability.is_open(s.map, tile))
		for c: Captain in s.captains:
			var d: float = (Vector2(tile) + Vector2(0.5, 0.5)).distance_to(
				Vector2(c.home_dock) + Vector2(0.5, 0.5))
			assert_gte(d, SimConstants.BOTTLE_DOCK_CLEAR_TILES)


func test_no_two_bottles_share_a_cell() -> void:
	var s: VoyageState = _voyage().get_state()
	for i: int in 10:
		s.tick = 1000 + i
		_due(s)
		s.bottles.clear()
		_bottle(s, Vector2i(30, 10))
		BottleSystem.spawn(s, [] as Array[GameEvent])
		assert_ne(s.bottles[1].tile, Vector2i(30, 10))


## Trailing captain 3 sits at (40, 10) with its surroundings revealed; the rivals are far.
func _trailing_setup() -> VoyageState:
	var s: VoyageState = _voyage().get_state()
	s.first_ship_of(1).position = Vector2(2.5, 10.5)
	s.first_ship_of(2).position = Vector2(57.5, 10.5)
	var mine: Ship = s.first_ship_of(3)
	mine.position = Vector2(40.5, 10.5)
	FogSystem.reveal(s.get_captain(3), s.map, mine.position)
	s.trailing = [3] as Array[int]
	return s


func test_a_trailing_captains_bottle_is_in_the_band_in_fog_and_unwatched() -> void:
	var s: VoyageState = _trailing_setup()
	var mine: Ship = s.first_ship_of(3)
	var rival: Ship = s.first_ship_of(2)
	rival.position = Vector2(44.5, 10.5)  # near enough to watch part of the band
	var captain: Captain = s.get_captain(3)
	for i: int in 40:
		s.bottles.clear()
		s.tick = 1000 + i
		_due(s)
		BottleSystem.spawn(s, [] as Array[GameEvent])
		var b: Bottle = s.bottles[0]
		var centre: Vector2 = Vector2(b.tile) + Vector2(0.5, 0.5)
		assert_eq(b.for_captain_id, 3)
		assert_between(centre.distance_to(mine.position), SimConstants.CATCHUP_MIN_TILES,
			SimConstants.CATCHUP_MAX_TILES)
		assert_eq(captain.fog[b.tile.y * W + b.tile.x], 1)
		assert_false(FogSystem.in_vision(centre - rival.position))
		assert_false(FogSystem.in_vision(centre - s.first_ship_of(1).position))


func test_band_bounds_are_inclusive_and_nothing_nearer_or_farther() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(1)
	var cells: Array[Vector2i] = BottleSystem._catchup_cells(s, 3)
	assert_false(cells.is_empty())
	var near_hit: bool = false
	for cell: Vector2i in cells:
		var d: float = (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(Vector2(40.5, 10.5))
		assert_gte(d, SimConstants.CATCHUP_MIN_TILES)
		assert_lte(d, SimConstants.CATCHUP_MAX_TILES)
		if is_equal_approx(d, SimConstants.CATCHUP_MIN_TILES):
			near_hit = true
	assert_true(near_hit, "a cell exactly 3 tiles away is a candidate")
	assert_true(cells.has(Vector2i(37, 10)))  # exactly 3 west
	assert_true(cells.has(Vector2i(48, 10)))  # exactly 8 east
	assert_false(cells.has(Vector2i(49, 10)))
	assert_false(cells.has(Vector2i(38, 10)))


func test_falls_back_to_an_ordinary_bottle_when_no_cell_qualifies() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(0)  # nothing revealed: no candidate in the band
	_due(s)
	s.tick = 1000
	s.next_bottle_tick = 1000
	BottleSystem.spawn(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 1)
	assert_eq(s.bottles[0].for_captain_id, -1)


func test_with_two_trailing_captains_the_target_rotates() -> void:
	var s: VoyageState = _trailing_setup()
	s.first_ship_of(1).position = Vector2(10.5, 10.5)
	FogSystem.reveal(s.get_captain(1), s.map, s.first_ship_of(1).position)
	s.trailing = [1, 3] as Array[int]
	var seen: Dictionary = {}
	for i: int in 40:
		s.bottles.clear()
		s.tick = 1000 + i
		_due(s)
		BottleSystem.spawn(s, [] as Array[GameEvent])
		seen[s.bottles[0].for_captain_id] = true
	assert_true(seen.has(1) and seen.has(3), "both trailing captains get bottles over time")


func test_unreachable_cells_are_not_candidates() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(1)
	# A wall of land splits the band: cells east of x=43 are cut off from the ship.
	for y: int in H:
		s.map.set_kind(Vector2i(43, y), TileKind.Kind.ROCK)
	var cells: Array[Vector2i] = BottleSystem._catchup_cells(s, 3)
	assert_false(cells.is_empty())
	for cell: Vector2i in cells:
		assert_lt(cell.x, 43)


# --- pickup ---

func test_pickup_reveals_the_nearest_spot_and_removes_the_bottle() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 3))
	_bottle(s, ship.cell())
	var events: Array[GameEvent] = []
	BottleSystem.collect(s, events)
	assert_eq(s.bottles.size(), 0)
	assert_eq(s.get_captain(1).known_treasure, [1] as Array[int])
	var got: Array[GameEvent] = SimHelpers.of_type(events, BottleSystem.EVENT_BOTTLE_COLLECTED)
	assert_eq(got.size(), 1)
	assert_eq(got[0].data["captain_id"], 1)
	assert_eq(got[0].data["ship_id"], ship.id)
	assert_false(got[0].data.has("spot_id"))
	assert_eq(SimHelpers.of_type(events, TreasureReveal.EVENT_TREASURE_REVEALED).size(), 1)


func test_pickup_with_nothing_to_reveal_leaves_the_bottle() -> void:
	var v: Voyage = _voyage()  # no treasure at all
	var s: VoyageState = v.get_state()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 3))
	_bottle(s, ship.cell())
	var events: Array[GameEvent] = []
	BottleSystem.collect(s, events)
	assert_eq(s.bottles.size(), 1)
	assert_eq(events.size(), 0)


func test_pickup_when_the_spot_is_already_known_leaves_the_bottle() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	s.get_captain(1).known_treasure.append(1)
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 3))
	_bottle(s, ship.cell())
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 1)


func test_two_ships_on_one_bottle_lowest_id_takes_it() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	SimHelpers.put(v, 1, Vector2i(15, 3))
	SimHelpers.put(v, 2, Vector2i(15, 3))
	_bottle(s, Vector2i(15, 3))
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.get_captain(1).known_treasure, [1] as Array[int])
	assert_eq(s.get_captain(2).known_treasure, [] as Array[int])


func test_one_bottle_per_ship_per_tick() -> void:
	var v: Voyage = _voyage([SimHelpers.treasure_site(1, Vector2i(20, 3), Vector2i(20, 3)),
		SimHelpers.treasure_site(2, Vector2i(22, 3), Vector2i(22, 3))] as Array[TreasureSite])
	var s: VoyageState = v.get_state()
	SimHelpers.put(v, 1, Vector2i(15, 3))
	_bottle(s, Vector2i(15, 3))
	_bottle(s, Vector2i(15, 3))  # two on one cell cannot happen by spawn, but must not double-take
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 1)
	assert_eq(s.get_captain(1).known_treasure.size(), 1)


func test_a_drenched_ship_and_a_full_hold_still_take_a_bottle() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 3))
	ship.drenched_ticks = 50
	for i: int in ShipClass.cargo_slots(ship.ship_class):
		ship.cargo.append("wood")
	_bottle(s, ship.cell())
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 0)
	assert_eq(ship.cargo.size(), ShipClass.cargo_slots(ship.ship_class))


func test_pickup_on_the_last_tick_still_works_and_expiry_is_on_its_tick() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(15, 3))
	_bottle(s, ship.cell(), 200)
	_bottle(s, Vector2i(40, 3), 200)
	s.tick = 199
	s.next_bottle_tick = 100000
	var events: Array[GameEvent] = []
	BottleSystem.collect(s, events)
	BottleSystem.spawn(s, events)
	assert_eq(s.bottles.size(), 1, "the one on the ship was taken, the other lives at 199")
	events.clear()
	s.tick = 200
	BottleSystem.collect(s, events)
	BottleSystem.spawn(s, events)
	assert_eq(s.bottles.size(), 0)
	assert_eq(SimHelpers.of_type(events, BottleSystem.EVENT_BOTTLE_EXPIRED).size(), 1)


func test_stepping_a_ship_over_a_bottle_collects_it() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	SimHelpers.put(v, 1, Vector2i(10, 3))
	_bottle(s, Vector2i(12, 3))
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(14, 3)))
	SimHelpers.step_n(v, 200)
	assert_eq(s.bottles.size(), 0)
	assert_eq(s.get_captain(1).known_treasure, [1] as Array[int])


# --- determinism and isolation ---

func test_same_seed_gives_the_same_bottles() -> void:
	var a: Voyage = _voyage(_spot(), 7)
	var b: Voyage = _voyage(_spot(), 7)
	SimHelpers.step_n(a, 3000)
	SimHelpers.step_n(b, 3000)
	var first: Array = []
	for bottle: Bottle in a.get_state().bottles:
		first.append(bottle.to_dict())
	var second: Array = []
	for bottle: Bottle in b.get_state().bottles:
		second.append(bottle.to_dict())
	assert_eq(first, second)
	assert_eq(a.get_state().next_bottle_id, b.get_state().next_bottle_id)
	assert_gt(a.get_state().next_bottle_id, 1, "some bottle spawned in 150 s")
	assert_eq(a.get_state().bottle_rng.get_state(), b.get_state().bottle_rng.get_state())


func test_a_different_seed_changes_the_bottles() -> void:
	var a: Voyage = _voyage(_spot(), 7)
	var b: Voyage = _voyage(_spot(), 8)
	assert_ne(a.get_state().bottle_rng.get_state(), b.get_state().bottle_rng.get_state())


func test_bottle_code_never_draws_from_the_sim_rng() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	var before: int = s.rng.get_state()
	for i: int in 20:
		s.tick = 1000 + i
		_due(s)
		BottleSystem.spawn(s, [] as Array[GameEvent])
	SimHelpers.put(v, 1, s.bottles[0].tile)
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.rng.get_state(), before)


# --- serialisation ---

func test_state_round_trips_with_bottles_and_lists() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	_bottle(s, Vector2i(10, 3)).for_captain_id = 2
	s.leaders = [1] as Array[int]
	s.trailing = [2, 3] as Array[int]
	var copy: VoyageState = VoyageState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_not_null(copy)
	assert_eq(StateHash.of(copy.to_dict()), StateHash.of(s.to_dict()))
	assert_eq(copy.bottles.size(), 1)
	assert_eq(copy.bottles[0].for_captain_id, 2)
	assert_eq(copy.leaders, [1] as Array[int])
	assert_eq(copy.trailing, [2, 3] as Array[int])


func test_state_hash_covers_bottles_and_lists() -> void:
	var s: VoyageState = _voyage().get_state()
	var base: String = StateHash.of(s.to_dict())
	s.leaders = [1] as Array[int]
	assert_ne(StateHash.of(s.to_dict()), base)
	s.leaders = [] as Array[int]
	_bottle(s, Vector2i(10, 3))
	assert_ne(StateHash.of(s.to_dict()), base)


func test_from_dict_rejects_bad_catchup_fields() -> void:
	var s: VoyageState = _voyage().get_state()
	_bottle(s, Vector2i(10, 3))
	var good: Dictionary = s.to_dict()
	assert_not_null(VoyageState.from_dict(good.duplicate(true)))
	for key: String in ["bottles", "next_bottle_id", "next_bottle_tick", "bottle_rng", "leaders",
			"trailing"]:
		var d: Dictionary = good.duplicate(true)
		d.erase(key)
		assert_null(VoyageState.from_dict(d), "missing " + key)
	var bad: Dictionary = good.duplicate(true)
	bad["next_bottle_id"] = 1  # the bottle's id 1 is not below the counter
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["leaders"] = [99]
	assert_null(VoyageState.from_dict(bad), "unknown captain")
	bad = good.duplicate(true)
	bad["trailing"] = [3, 2]
	assert_null(VoyageState.from_dict(bad), "unsorted")
	bad = good.duplicate(true)
	bad["trailing"] = [2, 2]
	assert_null(VoyageState.from_dict(bad), "duplicate")
	bad = good.duplicate(true)
	bad["leaders"] = [1.5]
	assert_null(VoyageState.from_dict(bad), "fraction")
	bad = good.duplicate(true)
	bad["bottles"][0]["tile"] = [999, 3]
	assert_null(VoyageState.from_dict(bad), "off the map")
	bad = good.duplicate(true)
	bad["bottles"][0]["for_captain_id"] = 77
	assert_null(VoyageState.from_dict(bad), "unknown target captain")


func test_bottle_from_dict_rejects_malformed_input() -> void:
	var good: Dictionary = {"id": 1, "tile": [3, 4], "expires_tick": 10, "for_captain_id": -1}
	assert_not_null(Bottle.from_dict(good))
	var bad: Dictionary = good.duplicate()
	bad["id"] = 0
	assert_null(Bottle.from_dict(bad))
	bad = good.duplicate()
	bad["expires_tick"] = -1
	assert_null(Bottle.from_dict(bad))
	bad = good.duplicate()
	bad["for_captain_id"] = 0
	assert_null(Bottle.from_dict(bad))
	bad = good.duplicate()
	bad["tile"] = "x"
	assert_null(Bottle.from_dict(bad))
	bad = good.duplicate()
	bad.erase("id")
	assert_null(Bottle.from_dict(bad))


# --- review additions ---

func test_draw_order_is_jitter_then_cell() -> void:
	var s: VoyageState = _voyage().get_state()
	var mirror := SeededRandom.new(1 ^ SimConstants.BOTTLE_SALT)
	var first: int = SimConstants.BOTTLE_FIRST_TICK + mirror.randi_range(
		-SimConstants.BOTTLE_JITTER_TICKS, SimConstants.BOTTLE_JITTER_TICKS)
	assert_eq(s.next_bottle_tick, first)
	var cells: Array[Vector2i] = BottleSystem._uniform_cells(s)
	s.tick = first
	BottleSystem.spawn(s, [] as Array[GameEvent])
	var next: int = first + SimConstants.BOTTLE_INTERVAL_TICKS + mirror.randi_range(
		-SimConstants.BOTTLE_JITTER_TICKS, SimConstants.BOTTLE_JITTER_TICKS)
	assert_eq(s.next_bottle_tick, next)
	assert_eq(s.bottles[0].tile, cells[mirror.randi_range(0, cells.size() - 1)])


func test_one_trailing_captain_costs_no_pick_draw() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(1)
	var cells: Array[Vector2i] = BottleSystem._catchup_cells(s, 3)
	var mirror := SeededRandom.new(0)
	mirror.set_state(s.bottle_rng.get_state())
	var jitter: int = mirror.randi_range(-SimConstants.BOTTLE_JITTER_TICKS,
		SimConstants.BOTTLE_JITTER_TICKS)
	s.tick = 1000
	s.next_bottle_tick = 1000
	BottleSystem.spawn(s, [] as Array[GameEvent])
	assert_eq(s.next_bottle_tick, 1000 + SimConstants.BOTTLE_CATCHUP_INTERVAL_TICKS + jitter)
	assert_eq(s.bottles[0].tile, cells[mirror.randi_range(0, cells.size() - 1)])


func test_spawn_event_names_the_tile_and_target() -> void:
	var s: VoyageState = _trailing_setup()
	s.tick = 1000
	s.next_bottle_tick = 1000
	var events: Array[GameEvent] = []
	BottleSystem.spawn(s, events)
	var e: GameEvent = events[0]
	assert_eq(e.data["bottle_id"], s.bottles[0].id)
	assert_eq(e.data["tile"], [s.bottles[0].tile.x, s.bottles[0].tile.y])
	assert_eq(e.data["for_captain_id"], 3)


func test_the_band_uses_the_nearest_of_several_ships_by_cell_centre() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(1)
	var far: Ship = SimHelpers.add_ship(Voyage.from_state(s), 3, Vector2i(10, 15))
	far.position = Vector2(10.5, 15.5)
	var cells: Array[Vector2i] = BottleSystem._catchup_cells(s, 3)
	assert_true(cells.has(Vector2i(37, 10)), "near the first ship")
	assert_true(cells.has(Vector2i(10, 12)), "3 tiles from the second ship")
	assert_false(cells.has(Vector2i(10, 6)), "9 tiles from the second ship")
	# A ship mid-cell counts from its cell centre: (40.9, 10.1) is in cell (40, 10).
	s.first_ship_of(3).position = Vector2(40.9, 10.1)
	cells = BottleSystem._catchup_cells(s, 3)
	assert_true(cells.has(Vector2i(37, 10)))
	assert_true(cells.has(Vector2i(48, 10)))


func test_a_second_trailing_captains_ship_does_not_exclude_cells() -> void:
	var s: VoyageState = _trailing_setup()
	s.get_captain(3).fog.fill(1)
	s.trailing = [2, 3] as Array[int]
	s.first_ship_of(2).position = Vector2(44.5, 10.5)  # trailing too: not a watcher
	assert_true(BottleSystem._catchup_cells(s, 3).has(Vector2i(43, 10)))
	s.trailing = [3] as Array[int]  # now it watches the cells around it
	assert_false(BottleSystem._catchup_cells(s, 3).has(Vector2i(43, 10)))


func test_dock_clearance_is_inclusive_at_exactly_the_limit() -> void:
	var s: VoyageState = _voyage().get_state()
	var cells: Array[Vector2i] = BottleSystem._uniform_cells(s)
	assert_true(cells.has(Vector2i(6, 10)), "exactly 6 tiles from the dock at (0, 10)")
	assert_false(cells.has(Vector2i(5, 10)))
	assert_eq(cells[0].y, 0)  # row-major: the first row comes first
	assert_true(cells[0].x < cells[1].x)


func test_ranking_follows_banking_inside_a_step() -> void:
	var v: Voyage = _voyage()
	var s: VoyageState = v.get_state()
	var ship: Ship = s.first_ship_of(1)
	ship.purse = 9
	ship.position = Vector2(s.get_captain(1).home_dock) + Vector2(0.5, 0.5)
	SimHelpers.step_n(v, 200)
	assert_gt(CatchUp.value_of(s.get_captain(1)), 0, "the purse was banked")
	assert_eq(s.leaders, [1] as Array[int])


func test_from_dict_rejects_more_bad_catchup_fields() -> void:
	var s: VoyageState = _voyage().get_state()
	_bottle(s, Vector2i(10, 3))
	_bottle(s, Vector2i(11, 3))
	var good: Dictionary = s.to_dict()
	var bad: Dictionary = good.duplicate(true)
	bad["bottles"][1]["id"] = bad["bottles"][0]["id"]
	assert_null(VoyageState.from_dict(bad), "duplicate id")
	bad = good.duplicate(true)
	bad["next_bottle_tick"] = -1
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["next_bottle_id"] = 0
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["bottle_rng"] = {"seed": "x"}
	assert_null(VoyageState.from_dict(bad), "malformed stream")


func test_a_blocked_reveal_leaves_the_bottle_for_a_second_ship_on_the_cell() -> void:
	var v: Voyage = _voyage(_spot())
	var s: VoyageState = v.get_state()
	s.get_captain(1).known_treasure.append(1)  # captain 1 has nothing left to learn
	SimHelpers.put(v, 1, Vector2i(15, 3))
	SimHelpers.put(v, 2, Vector2i(15, 3))
	_bottle(s, Vector2i(15, 3))
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 0)
	assert_eq(s.get_captain(2).known_treasure, [1] as Array[int])
