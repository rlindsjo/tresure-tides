extends GutTest
## Dug treasure comes back hidden after a delay (BAL-4).

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 1
const BASE: int = SimConstants.TREASURE_RESPAWN_TICKS
const JITTER: int = SimConstants.TREASURE_RESPAWN_JITTER_TICKS
const ACCESS_1: Vector2i = Vector2i(8, 1)
const ACCESS_2: Vector2i = Vector2i(4, 1)
## Ticks of a dig with no walking or rowing, and the tick it completes on.
const DIG: int = SimConstants.DIG_BASE_TICKS
const DUG_AT: int = DIG - 1


## Two captains; spot 1 (and 2 if asked) with no walking or rowing. No merchants,
## bottles or event, so nothing else reveals treasure.
func _voyage(spot_count: int = 1, seed_value: int = SEED) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[Vector2i(0, 1), Vector2i(11, 1)] as Array[Vector2i])
	var spots: Array[TreasureSite] = [SimHelpers.treasure_site(1, Vector2i(8, 0), ACCESS_1),
		SimHelpers.treasure_site(2, Vector2i(4, 0), ACCESS_2)]
	m.treasure_spots = spots.slice(0, spot_count)
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, seed_value, 600.0, [SLOOP, SLOOP] as Array[int]))
	v.get_state().next_bottle_tick = 1000000
	v.get_state().event = null
	return v


## Captain 1 knows spot 1 and is parked on its access cell.
func _park_digger(v: Voyage) -> Ship:
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	var ship: Ship = SimHelpers.put(v, 1, ACCESS_1)
	SimHelpers.order_work(v, ship, "treasure", 1)
	return ship


## Steps until `tick` is the next tick to run.
func _run_to(v: Voyage, tick: int) -> Array[GameEvent]:
	return SimHelpers.run_events(v, tick - v.get_state().tick)


func _reveal(v: Voyage, captain_id: int) -> int:
	return TreasureReveal.reveal_nearest(v.get_state(), v.get_state().get_captain(captain_id),
		ACCESS_1, [] as Array[GameEvent])


func _delays(seed_value: int, count: int) -> Array[int]:
	var rng := SeededRandom.new(seed_value ^ SimConstants.TREASURE_SALT)
	var out: Array[int] = []
	for i: int in count:
		out.append(BASE + rng.randi_range(-JITTER, JITTER))
	return out


func _hash(v: Voyage) -> String:
	return StateHash.of(v.get_state().to_dict())


func test_delay_is_90_seconds_plus_or_minus_15() -> void:
	assert_eq(BASE, 90 * SimConstants.TICKS_PER_SECOND)
	assert_eq(JITTER, 15 * SimConstants.TICKS_PER_SECOND)


func test_dig_sets_respawn_tick_from_the_treasure_stream() -> void:
	var seen: Dictionary = {}
	for seed_value: int in range(1, 6):
		var v: Voyage = _voyage(1, seed_value)
		_park_digger(v)
		_run_to(v, DIG)
		var spot: TreasureSpot = v.get_state().treasure[0]
		assert_true(spot.dug)
		assert_eq(spot.respawn_at, DUG_AT + _delays(seed_value, 1)[0])
		assert_between(spot.respawn_at, DUG_AT + BASE - JITTER, DUG_AT + BASE + JITTER)
		seen[spot.respawn_at] = true
	assert_gt(seen.size(), 1, "the delay is jittered")


func test_digs_on_the_same_tick_draw_in_ship_id_order() -> void:
	var v: Voyage = _voyage(2)
	var state: VoyageState = v.get_state()
	# The lower ship id digs the higher spot id.
	state.get_captain(1).known_treasure = [2] as Array[int]
	state.get_captain(2).known_treasure = [1] as Array[int]
	SimHelpers.order_work(v, SimHelpers.put(v, 1, ACCESS_2), "treasure", 2)
	SimHelpers.order_work(v, SimHelpers.put(v, 2, ACCESS_1), "treasure", 1)
	_run_to(v, DIG)
	var delays: Array[int] = _delays(SEED, 2)
	assert_ne(delays[0], delays[1], "fixture needs two different draws")
	assert_eq(state.get_treasure(2).respawn_at, DUG_AT + delays[0])
	assert_eq(state.get_treasure(1).respawn_at, DUG_AT + delays[1])


func test_spot_comes_back_at_its_tick_and_not_one_tick_before() -> void:
	var v: Voyage = _voyage()
	_park_digger(v)
	_run_to(v, DIG)
	var spot: TreasureSpot = v.get_state().treasure[0]
	var due: int = spot.respawn_at
	var before: Array[GameEvent] = _run_to(v, due)  # ran ticks up to due - 1
	assert_true(spot.dug)
	assert_eq(SimHelpers.of_type(before, TreasureRespawn.EVENT_TREASURE_RESPAWNED).size(), 0)
	var events: Array[GameEvent] = SimHelpers.of_type(SimHelpers.run_events(v, 1),
		TreasureRespawn.EVENT_TREASURE_RESPAWNED)
	assert_false(spot.dug)
	assert_eq(spot.respawn_at, -1)
	assert_eq(events.size(), 1)
	assert_eq(events[0].tick, due)
	assert_eq(events[0].data, {"spot_id": 1}, "public: no captain id")


func test_every_captain_forgets_a_respawned_spot() -> void:
	var v: Voyage = _voyage(2)
	_park_digger(v)
	var first: Captain = v.get_state().get_captain(1)
	var second: Captain = v.get_state().get_captain(2)
	first.known_treasure = [1, 2] as Array[int]
	second.known_treasure = [2, 1] as Array[int]
	_run_to(v, DIG)
	_run_to(v, v.get_state().treasure[0].respawn_at)
	assert_true(first.known_treasure.has(1), "kept until the respawn")
	v.step()
	assert_eq(first.known_treasure, [2] as Array[int])
	assert_eq(second.known_treasure, [2] as Array[int])


func test_spots_due_together_respawn_in_id_order() -> void:
	var v: Voyage = _voyage(2)
	for spot: TreasureSpot in v.get_state().treasure:
		spot.dug = true
		spot.respawn_at = 5
	var events: Array[GameEvent] = SimHelpers.of_type(SimHelpers.run_events(v, 6),
		TreasureRespawn.EVENT_TREASURE_RESPAWNED)
	assert_eq(events.map(func(e: GameEvent) -> int: return e.data["spot_id"]), [1, 2])


func test_a_bottle_finds_nothing_before_the_respawn_and_reveals_after() -> void:
	var v: Voyage = _voyage()
	_park_digger(v)
	_run_to(v, DIG)
	var state: VoyageState = v.get_state()
	assert_eq(_reveal(v, 2), -1, "nothing to reveal while dug")
	var bottle := Bottle.new()
	bottle.id = state.next_bottle_id
	state.next_bottle_id += 1
	bottle.tile = Vector2i(5, 2)
	bottle.expires_tick = 100000
	state.bottles = [bottle] as Array[Bottle]
	SimHelpers.put(v, 2, bottle.tile)
	v.step()
	assert_eq(state.bottles.size(), 1, "left lying while there is nothing to reveal")
	_run_to(v, state.treasure[0].respawn_at + 1)
	assert_true(state.get_captain(2).known_treasure.is_empty(), "hidden until revealed")
	v.step()
	assert_eq(state.bottles.size(), 0)
	assert_eq(state.get_captain(2).known_treasure, [1] as Array[int])


func test_parked_ship_digs_again_only_after_a_new_reveal_and_is_paid_again() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = _park_digger(v)
	_run_to(v, DIG)
	assert_eq(ship.purse, SalvageSystem.TREASURE_GOLD)
	var due: int = v.get_state().treasure[0].respawn_at
	var events: Array[GameEvent] = _run_to(v, due + DIG + 10)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG).size(), 0)
	assert_eq(ship.action_kind, Ship.ActionKind.NONE)
	assert_eq(_reveal(v, 1), 1)
	SimHelpers.order_work(v, ship, "treasure", 1)  # a finished order is not repeated
	events = SimHelpers.run_events(v, DIG)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_TREASURE_DUG).size(), 1)
	assert_eq(ship.purse, 2 * SalvageSystem.TREASURE_GOLD)
	assert_true(v.get_state().treasure[0].dug)


func test_snapshot_mid_countdown_continues_to_the_same_hash() -> void:
	var v: Voyage = _voyage()
	_park_digger(v)
	_run_to(v, DIG + 100)
	var json: String = JSON.stringify(v.get_state().to_dict(), "", true, true)
	var state: VoyageState = VoyageState.from_dict(JSON.parse_string(json))
	assert_not_null(state)
	var copy: Voyage = Voyage.from_state(state)
	assert_eq(_hash(copy), _hash(v))
	var due: int = v.get_state().treasure[0].respawn_at
	for each: Voyage in [v, copy] as Array[Voyage]:
		_run_to(each, due + 1)
		assert_eq(_reveal(each, 1), 1)
		SimHelpers.order_work(each, each.get_state().ships[0], "treasure", 1)
		_run_to(each, due + 1 + DIG)  # second dig: second draw of the stream
	assert_eq(copy.get_state().treasure[0].respawn_at, due + DIG + _delays(SEED, 2)[1])
	assert_eq(_hash(copy), _hash(v))


func test_same_seed_and_commands_give_the_same_hash_across_a_respawn() -> void:
	var hashes: Array[String] = []
	for i: int in 2:
		var v: Voyage = _voyage()
		v.get_state().get_captain(1).known_treasure = [1] as Array[int]
		assert_true(SimHelpers.order_work(v, v.get_state().ships[0], "treasure", 1))
		var events: Array[GameEvent] = _run_to(v, 3000)
		assert_eq(SimHelpers.of_type(events, TreasureRespawn.EVENT_TREASURE_RESPAWNED).size(), 1)
		hashes.append(_hash(v))
	assert_eq(hashes[0], hashes[1])


func test_digging_draws_only_from_the_treasure_stream() -> void:
	var dig: Voyage = _voyage()
	var idle: Voyage = _voyage()
	_park_digger(dig)
	SimHelpers.put(idle, 1, ACCESS_1)
	_run_to(dig, DIG)
	_run_to(idle, DIG)
	var a: VoyageState = dig.get_state()
	var b: VoyageState = idle.get_state()
	assert_true(a.treasure[0].dug)
	assert_eq(a.rng.to_dict(), b.rng.to_dict())
	assert_eq(a.bottle_rng.to_dict(), b.bottle_rng.to_dict())
	assert_ne(a.treasure_rng.to_dict(), b.treasure_rng.to_dict())


func test_from_dict_rejects_malformed_respawn_fields() -> void:
	var dug: TreasureSpot = _voyage().get_state().treasure[0]
	dug.dug = true
	dug.respawn_at = 500
	assert_eq(TreasureSpot.from_dict(dug.to_dict()).respawn_at, 500)
	var undug: Dictionary = dug.to_dict()
	undug["dug"] = false
	undug["respawn_at"] = -1
	assert_not_null(TreasureSpot.from_dict(undug))
	var missing: Dictionary = dug.to_dict()
	missing.erase("respawn_at")
	assert_null(TreasureSpot.from_dict(missing))
	for bad: Array in [[true, "500"], [true, 500.5], [true, -1], [false, 500], [false, -2]]:
		var d: Dictionary = dug.to_dict()
		d["dug"] = bad[0]
		d["respawn_at"] = bad[1]
		assert_null(TreasureSpot.from_dict(d), str(bad))


func test_from_dict_requires_a_valid_treasure_stream() -> void:
	var good: Dictionary = _voyage().get_state().to_dict()
	assert_not_null(VoyageState.from_dict(good))
	var bad: Dictionary = good.duplicate(true)
	bad.erase("treasure_rng")
	assert_null(VoyageState.from_dict(bad), "missing")
	for value: Variant in [5, {"seed": "x"}, {"seed": "1", "state": "x"}]:
		bad = good.duplicate(true)
		bad["treasure_rng"] = value
		assert_null(VoyageState.from_dict(bad), str(value))
