extends GutTest
## Dropped crates: spawning, grabbing, expiry and dictionaries (spec M3 T3).

const SLOOP: int = ShipClass.Kind.SLOOP
const AT: Vector2 = Vector2(10.5, 2.5)


## Two sloops on a 40x5 sea; ship A (captain 1) sits at AT, B (captain 2) far away.
func _voyage() -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 2), Vector2i(39, 2)]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 5), docks,
		[SLOOP, SLOOP] as Array[int], 100.0)
	_a(v).position = AT
	_b(v).position = Vector2(30.5, 2.5)
	return v


func _a(v: Voyage) -> Ship:
	return v.get_state().first_ship_of(1)


func _b(v: Voyage) -> Ship:
	return v.get_state().first_ship_of(2)


## A crate placed exactly at `position` (the spawn offset is overwritten).
func _crate(v: Voyage, position: Vector2, kind: String = "wood") -> DroppedCrate:
	var crate: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), Vector2.ZERO, kind,
		DroppedCrate.SOURCE_SHIP, 2)
	crate.position = position
	return crate


# --- spawning ---

func test_spawn_uses_own_ids_and_sets_expiry() -> void:
	var v: Voyage = _voyage()
	var ship_ids_next: int = v.get_state().ids.next_id()
	SimHelpers.step_n(v, 5)
	var first: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), AT, "fish",
		DroppedCrate.SOURCE_MERCHANT, -1)
	var second: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), AT, "wood",
		DroppedCrate.SOURCE_SHIP, 2)
	assert_eq([first.id, second.id], [1, 2])
	assert_eq(v.get_state().next_drop_id, 3)
	assert_eq(v.get_state().ids.next_id(), ship_ids_next)
	assert_eq(first.expires_tick, 5 + SimConstants.DROPPED_CRATE_LIFETIME_TICKS)
	assert_eq(first.source, "merchant")
	assert_eq(first.source_captain_id, -1)
	assert_eq(second.source_captain_id, 2)
	assert_eq(v.get_state().dropped.size(), 2)


func test_spawn_offset_lands_outside_the_grab_range_and_differs_by_id() -> void:
	var v: Voyage = _voyage()
	var seen: Array[Vector2] = []
	for i: int in 8:
		var crate: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), AT, "wood",
			DroppedCrate.SOURCE_SHIP, 1)
		assert_gt(crate.position.distance_to(AT), SimConstants.GRAB_RANGE_TILES)
		assert_false(seen.has(crate.position))
		seen.append(crate.position)


# --- grabbing ---

func test_spawn_falls_back_to_the_drop_position_when_the_spot_is_off_the_map() -> void:
	var v: Voyage = _voyage()
	var corner := Vector2(0.5, 0.5)
	var fell_back: int = 0
	for i: int in 8:
		var crate: DroppedCrate = DroppedCrateSystem.spawn(v.get_state(), corner, "wood",
			DroppedCrate.SOURCE_SHIP, 1)
		var cell := Vector2i(floori(crate.position.x), floori(crate.position.y))
		assert_true(v.get_state().map.in_bounds(cell))
		if crate.position == corner:
			fell_back += 1
	assert_gt(fell_back, 0)

func test_ship_within_range_grabs_a_crate_and_gets_an_event() -> void:
	var v: Voyage = _voyage()
	var crate: DroppedCrate = _crate(v, AT + Vector2(0.5, 0.0), "fish")
	crate.source = DroppedCrate.SOURCE_MERCHANT
	crate.source_captain_id = -1
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_a(v).cargo, ["fish"] as Array[String])
	assert_eq(v.get_state().dropped.size(), 0)
	var grabbed: Array[GameEvent] = SimHelpers.of_type(events,
		DroppedCrateSystem.EVENT_CRATE_GRABBED)
	assert_eq(grabbed.size(), 1)
	assert_eq(grabbed[0].data["ship_id"], _a(v).id)
	assert_eq(grabbed[0].data["captain_id"], 1)
	assert_eq(grabbed[0].data["drop_id"], crate.id)
	assert_eq(grabbed[0].data["kind"], "fish")
	assert_eq(grabbed[0].data["source"], "merchant")
	assert_eq(grabbed[0].data["source_captain_id"], -1)


func test_crate_outside_the_range_is_not_grabbed() -> void:
	var v: Voyage = _voyage()
	_crate(v, AT + Vector2(0.75, 0.0))
	SimHelpers.step_n(v, 3)
	assert_eq(_a(v).cargo.size(), 0)
	assert_eq(v.get_state().dropped.size(), 1)


func test_full_hold_does_not_grab() -> void:
	var v: Voyage = _voyage()
	_a(v).cargo = ["wood", "wood", "wood"] as Array[String]
	_crate(v, AT)
	SimHelpers.step_n(v, 3)
	assert_eq(_a(v).cargo.size(), 3)
	assert_eq(v.get_state().dropped.size(), 1)


func test_ship_with_one_free_slot_takes_only_the_lowest_id_crate() -> void:
	var v: Voyage = _voyage()
	_a(v).cargo = ["wood", "wood"] as Array[String]
	_crate(v, AT, "fish")
	_crate(v, AT, "wood")
	v.step()
	assert_eq(_a(v).cargo, ["wood", "wood", "fish"] as Array[String])
	assert_eq(v.get_state().dropped.size(), 1)
	assert_eq(v.get_state().dropped[0].id, 2)


func test_lowest_ship_id_wins_a_tie() -> void:
	var v: Voyage = _voyage()
	_b(v).position = AT + Vector2(0.25, 0.0)
	_crate(v, AT + Vector2(0.125, 0.0))
	v.step()
	assert_eq(_a(v).cargo.size(), 1)
	assert_eq(_b(v).cargo.size(), 0)


func test_next_ship_takes_it_when_the_lowest_id_ship_is_full() -> void:
	var v: Voyage = _voyage()
	_b(v).position = AT + Vector2(0.25, 0.0)
	_a(v).cargo = ["wood", "wood", "wood"] as Array[String]
	_crate(v, AT + Vector2(0.125, 0.0))
	v.step()
	assert_eq(_a(v).cargo.size(), 3)
	assert_eq(_b(v).cargo.size(), 1)


func test_grabbing_does_not_take_the_ships_order_away() -> void:
	var v: Voyage = _voyage()
	assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(25, 2))))
	_crate(v, AT + Vector2(0.5, 0.0))
	v.step()
	assert_eq(_a(v).cargo.size(), 1)
	assert_eq(_a(v).order_kind, Ship.OrderKind.SAIL)
	assert_false(_a(v).is_stopped())


func test_drenched_ship_can_still_grab() -> void:
	var v: Voyage = _voyage()
	_a(v).drenched_ticks = 20
	_crate(v, AT)
	v.step()
	assert_eq(_a(v).cargo.size(), 1)


# --- expiry ---

func test_crate_lives_exactly_600_ticks_then_expires_with_an_event() -> void:
	var v: Voyage = _voyage()
	_crate(v, Vector2(20.5, 0.5))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 600)  # ticks 0..599
	assert_eq(v.get_state().dropped.size(), 1)
	assert_eq(SimHelpers.of_type(events, DroppedCrateSystem.EVENT_DROPPED_CRATE_EXPIRED).size(), 0)
	events = SimHelpers.run_events(v, 1)  # tick 600
	assert_eq(v.get_state().dropped.size(), 0)
	var expired: Array[GameEvent] = SimHelpers.of_type(events,
		DroppedCrateSystem.EVENT_DROPPED_CRATE_EXPIRED)
	assert_eq(expired.size(), 1)
	assert_eq(expired[0].tick, 600)
	assert_eq(expired[0].data["drop_id"], 1)


func test_crate_in_reach_on_its_expiry_tick_is_not_grabbed() -> void:
	var v: Voyage = _voyage()
	var crate: DroppedCrate = _crate(v, Vector2(20.5, 0.5))
	SimHelpers.step_n(v, 600)
	crate.position = AT  # the ship arrives exactly when the crate runs out
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_a(v).cargo.size(), 0)
	assert_eq(SimHelpers.of_type(events, DroppedCrateSystem.EVENT_DROPPED_CRATE_EXPIRED).size(), 1)


func test_crate_in_reach_on_its_last_tick_is_grabbed() -> void:
	var v: Voyage = _voyage()
	var crate: DroppedCrate = _crate(v, Vector2(20.5, 0.5))
	SimHelpers.step_n(v, 599)
	crate.position = AT
	v.step()
	assert_eq(_a(v).cargo.size(), 1)
	assert_eq(v.get_state().dropped.size(), 0)


# --- dictionaries ---

func test_dropped_crate_round_trip() -> void:
	var c := DroppedCrate.new()
	c.id = 4
	c.position = Vector2(3.5, 1.25)
	c.kind = "fish"
	c.expires_tick = 700
	c.source = DroppedCrate.SOURCE_MERCHANT
	c.source_captain_id = -1
	var back: DroppedCrate = DroppedCrate.from_dict(c.to_dict())
	assert_not_null(back)
	assert_eq(back.to_dict(), c.to_dict())


func test_dropped_crate_from_dict_rejects_malformed_fields() -> void:
	var c := DroppedCrate.new()
	c.id = 4
	var good: Dictionary = c.to_dict()
	assert_not_null(DroppedCrate.from_dict(good))
	var cases: Array[Dictionary] = [
		{"id": 0}, {"id": "x"}, {"kind": "gold"}, {"kind": 1}, {"source": "sky"},
		{"position": [1.0]}, {"position": "x"}, {"expires_tick": -1},
		{"expires_tick": null}, {"source_captain_id": "x"},
	]
	for patch: Dictionary in cases:
		var d: Dictionary = good.duplicate(true)
		for key: String in patch:
			d[key] = patch[key]
		assert_null(DroppedCrate.from_dict(d), str(patch))
	for key: String in ["id", "position", "kind", "expires_tick", "source", "source_captain_id"]:
		var d: Dictionary = good.duplicate(true)
		d.erase(key)
		assert_null(DroppedCrate.from_dict(d), "missing " + key)


func test_dropped_crates_change_the_state_hash() -> void:
	var v: Voyage = _voyage()
	var before: String = StateHash.of(v.get_state().to_dict())
	_crate(v, Vector2(20.5, 0.5))
	assert_ne(StateHash.of(v.get_state().to_dict()), before)
