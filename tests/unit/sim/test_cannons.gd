extends GutTest
## TargetCommand rules, cannons, paint balls and hits (spec M3 T3).
## Map: 40x5 sea, home docks at (0,2) and (39,2), so mid-sea ships are far
## outside every home zone. Captain 1 is "A", captain 2 is "B".

const SLOOP: int = ShipClass.Kind.SLOOP
const BRIG: int = ShipClass.Kind.BRIGANTINE
const GALLEON: int = ShipClass.Kind.GALLEON
const A_POS: Vector2 = Vector2(15.5, 2.5)


## A at (15.5, 2.5), B `gap` tiles to the east. Sizes are the ship classes.
func _duel(gap: float = 5.0, a_class: int = SLOOP, b_class: int = SLOOP) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 2), Vector2i(39, 2)]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 5), docks,
		[a_class, b_class] as Array[int], 100.0)
	_a(v).position = A_POS
	_b(v).position = A_POS + Vector2(gap, 0.0)
	return v


func _a(v: Voyage) -> Ship:
	return v.get_state().first_ship_of(1)


func _b(v: Voyage) -> Ship:
	return v.get_state().first_ship_of(2)


## A targets B directly in the state (bypasses the visibility check of the command).
func _aim(v: Voyage) -> void:
	_a(v).target_kind = TargetCommand.KIND_SHIP
	_a(v).target_id = _b(v).id


func _target_cmd(_v: Voyage, captain: int, ship_id: int, tick: int, target_id: int,
		kind: String = TargetCommand.KIND_SHIP) -> TargetCommand:
	var c := TargetCommand.new()
	c.captain_id = captain
	c.ship_id = ship_id
	c.tick = tick
	c.target_kind = kind
	c.target_id = target_id
	return c


func _rejections(events: Array[GameEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED):
		out.append(e.data["reason"])
	return out


func _ticks(events: Array[GameEvent]) -> Array[int]:
	var out: Array[int] = []
	for e: GameEvent in events:
		out.append(e.tick)
	return out


# --- TargetCommand rules ---

func test_target_command_sets_the_target_and_aim_offset() -> void:
	var v: Voyage = _duel()
	var c: TargetCommand = _target_cmd(v, 1, _a(v).id, 0, _b(v).id)
	c.aim_offset = Vector2(0.0, 1.5)
	assert_true(v.submit(c))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(_rejections(events).size(), 0)
	assert_eq(_a(v).target_kind, "ship")
	assert_eq(_a(v).target_id, _b(v).id)
	assert_eq(_a(v).target_aim_offset, Vector2(0.0, 1.5))


func test_target_command_does_not_steer() -> void:
	var v: Voyage = _duel()
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, _b(v).id)))
	v.step()
	assert_true(_a(v).is_stopped())
	assert_eq(_a(v).order_kind, Ship.OrderKind.NONE)


func test_target_rejected_not_your_ship() -> void:
	var v: Voyage = _duel()
	assert_true(v.submit(_target_cmd(v, 1, _b(v).id, 0, _a(v).id)))
	assert_eq(_rejections(SimHelpers.run_events(v, 1)), ["not_your_ship"] as Array[String])
	assert_eq(_b(v).target_kind, "")


func test_target_rejected_no_target_for_unknown_ship_and_for_merchants() -> void:
	var v: Voyage = _duel()
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, 999)))
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, _b(v).id, TargetCommand.KIND_MERCHANT)))
	assert_eq(_rejections(SimHelpers.run_events(v, 1)),
		["no_target", "no_target"] as Array[String])
	assert_eq(_a(v).target_kind, "")


func test_target_rejected_own_ship() -> void:
	var v: Voyage = _duel()
	var second: Ship = SimHelpers.add_ship(v, 1, Vector2i(14, 2))
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, second.id)))
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, _a(v).id)))
	assert_eq(_rejections(SimHelpers.run_events(v, 1)), ["own_ship", "own_ship"] as Array[String])


func test_target_rejected_not_visible_at_the_vision_edge() -> void:
	var seen: Voyage = _duel(FogSystem.VISION_RADIUS)
	assert_true(seen.submit(_target_cmd(seen, 1, _a(seen).id, 0, _b(seen).id)))
	assert_eq(_rejections(SimHelpers.run_events(seen, 1)).size(), 0)
	var hidden: Voyage = _duel(FogSystem.VISION_RADIUS + 0.01)
	assert_true(hidden.submit(_target_cmd(hidden, 1, _a(hidden).id, 0, _b(hidden).id)))
	assert_eq(_rejections(SimHelpers.run_events(hidden, 1)), ["not_visible"] as Array[String])
	assert_eq(_a(hidden).target_kind, "")


func test_target_rejected_while_drenched() -> void:
	var v: Voyage = _duel()
	_a(v).drenched_ticks = 30
	assert_true(v.submit(_target_cmd(v, 1, _a(v).id, 0, _b(v).id)))
	assert_eq(_rejections(SimHelpers.run_events(v, 1)), ["drenched"] as Array[String])


func test_drench_keeps_the_existing_target() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_a(v).paint_coverage = 75
	for i: int in 15:
		_a(v).paint_layers.append(2)
	PaintRules.apply_hit(_a(v), 2, [] as Array[GameEvent], 0)
	assert_gt(_a(v).drenched_ticks, 0)
	assert_eq(_a(v).target_id, _b(v).id)


func test_cancel_clears_the_target_too() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_a(v).target_aim_offset = Vector2(1, 0)
	var cancel := CancelCommand.new()
	cancel.captain_id = 1
	cancel.ship_id = _a(v).id
	cancel.tick = 0
	assert_true(v.submit(cancel))
	v.step()
	assert_eq(_a(v).target_kind, "")
	assert_eq(_a(v).target_id, -1)
	assert_eq(_a(v).target_aim_offset, Vector2.ZERO)
	assert_eq(v.get_state().balls.size(), 0)


func test_target_survives_a_new_sail_order() -> void:
	var v: Voyage = _duel()
	_aim(v)
	assert_true(v.submit(SimHelpers.sail(v, 1, 0, Vector2i(14, 2))))
	v.step()
	assert_eq(_a(v).target_id, _b(v).id)


# --- range ---

func test_fires_at_exactly_six_tiles_but_not_at_6_01() -> void:
	var in_range: Voyage = _duel(6.0)
	_aim(in_range)
	in_range.step()
	assert_eq(in_range.get_state().balls.size(), 1)
	var out_of_range: Voyage = _duel(6.01)
	_aim(out_of_range)
	out_of_range.step()
	assert_eq(out_of_range.get_state().balls.size(), 0)


func test_does_not_fire_without_a_target_or_at_a_vanished_ship() -> void:
	var v: Voyage = _duel()
	v.step()
	assert_eq(v.get_state().balls.size(), 0)
	_a(v).target_kind = TargetCommand.KIND_SHIP
	_a(v).target_id = 12345
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(v.get_state().balls.size(), 0)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 1)
	assert_eq(_a(v).target_kind, "")


func test_merchant_target_is_lost_at_once_while_no_merchants_exist() -> void:
	var v: Voyage = _duel()
	_a(v).target_kind = TargetCommand.KIND_MERCHANT
	_a(v).target_id = 1
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 1)
	assert_eq(_a(v).target_kind, "")


# --- home zone ---

func test_no_shooting_when_the_shooter_is_inside_a_home_zone() -> void:
	# Dock (0,2) has its centre at (0.5, 2.5); 6.0 away is still inside.
	var inside: Voyage = _duel()
	_a(inside).position = Vector2(6.5, 2.5)
	_b(inside).position = Vector2(11.5, 2.5)
	_aim(inside)
	inside.step()
	assert_eq(inside.get_state().balls.size(), 0)
	var outside: Voyage = _duel()
	_a(outside).position = Vector2(6.51, 2.5)
	_b(outside).position = Vector2(11.51, 2.5)
	_aim(outside)
	outside.step()
	assert_eq(outside.get_state().balls.size(), 1)


func test_no_shooting_when_the_target_is_inside_a_home_zone() -> void:
	var inside: Voyage = _duel()
	_b(inside).position = Vector2(6.5, 2.5)
	_a(inside).position = Vector2(11.5, 2.5)
	_aim(inside)
	inside.step()
	assert_eq(inside.get_state().balls.size(), 0)
	var outside: Voyage = _duel()
	_b(outside).position = Vector2(6.51, 2.5)
	_a(outside).position = Vector2(11.51, 2.5)
	_aim(outside)
	outside.step()
	assert_eq(outside.get_state().balls.size(), 1)


func test_home_zone_is_around_every_home_dock() -> void:
	var v: Voyage = _duel()
	_a(v).position = Vector2(33.5, 2.5)  # 6.0 from the dock centre (39.5, 2.5)
	_b(v).position = Vector2(28.5, 2.5)
	_aim(v)
	v.step()
	assert_eq(v.get_state().balls.size(), 0)


# --- reload and volleys ---

func test_reload_and_volley_size_per_class() -> void:
	var reloads: Dictionary = {SLOOP: 40, BRIG: 50, GALLEON: 60}
	var cannons: Dictionary = {SLOOP: 1, BRIG: 2, GALLEON: 3}
	for kind: int in [SLOOP, BRIG, GALLEON]:
		var v: Voyage = _duel(5.0, kind)
		_aim(v)
		var events: Array[GameEvent] = SimHelpers.run_events(v, int(reloads[kind]) + 1)
		var fired: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_FIRED)
		assert_eq(fired.size(), 2 * int(cannons[kind]), "class %d" % kind)
		var expected: Array[int] = []
		for i: int in int(cannons[kind]):
			expected.append(0)
		for i: int in int(cannons[kind]):
			expected.append(int(reloads[kind]))
		assert_eq(_ticks(fired), expected, "class %d" % kind)


func test_volley_balls_have_own_ids_not_from_the_ship_id_allocator() -> void:
	var v: Voyage = _duel(5.0, GALLEON)
	var next_ship_id: int = v.get_state().ids.next_id()
	_aim(v)
	v.step()
	var balls: Array[PaintBall] = v.get_state().balls
	assert_eq(balls.size(), 3)
	assert_eq([balls[0].id, balls[1].id, balls[2].id], [1, 2, 3])
	assert_eq(v.get_state().next_ball_id, 4)
	assert_eq(v.get_state().ids.next_id(), next_ship_id)


func test_galleon_balls_are_spread_by_0_3_and_brigantine_by_0_2() -> void:
	var galleon: Voyage = _duel(5.0, GALLEON)
	_aim(galleon)
	galleon.step()
	var ys: Array[float] = []
	for b: PaintBall in galleon.get_state().balls:
		ys.append(b.to.y)
		assert_almost_eq(b.to.x, 20.5, 0.0001)
	ys.sort()
	assert_almost_eq(ys[0], 2.2, 0.0001)
	assert_almost_eq(ys[1], 2.5, 0.0001)
	assert_almost_eq(ys[2], 2.8, 0.0001)
	var brig: Voyage = _duel(5.0, BRIG)
	_aim(brig)
	brig.step()
	var by: Array[float] = []
	for b: PaintBall in brig.get_state().balls:
		by.append(b.to.y)
	by.sort()
	assert_almost_eq(by[0], 2.3, 0.0001)
	assert_almost_eq(by[1], 2.7, 0.0001)


func test_ball_flight_takes_ceil_of_distance_over_speed_in_ticks() -> void:
	# 6 tiles at 12 tiles/s = 0.5 s = 10 ticks; 5 tiles = 8.33 -> 9 ticks.
	for row: Array in [[6.0, 10], [5.0, 9], [0.5, 1]]:
		var v: Voyage = _duel(row[0])
		_aim(v)
		v.step()
		var ball: PaintBall = v.get_state().balls[0]
		assert_eq(ball.fire_tick, 0)
		assert_eq(ball.arrive_tick, row[1], "gap %s" % str(row[0]))


func test_shot_fired_event_carries_the_ball_data() -> void:
	var v: Voyage = _duel()
	_aim(v)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	var fired: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_FIRED)
	assert_eq(fired.size(), 1)
	var data: Dictionary = fired[0].data
	assert_eq(data["ball_id"], 1)
	assert_eq(data["ship_id"], _a(v).id)
	assert_eq(data["captain_id"], 1)
	assert_eq(data["target_id"], _b(v).id)
	assert_eq(data["arrive_tick"], 9)
	assert_eq(data["from"], [15.5, 2.5])


func test_aim_offset_moves_the_aim_point_and_can_cause_a_miss() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_a(v).target_aim_offset = Vector2(0.0, 1.5)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	var missed: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_MISSED)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].data["reason"], CannonSystem.MISS_DODGED)
	assert_eq(_b(v).paint_coverage, 0)


# --- resolution ---

func test_ball_hits_a_stationary_target_on_its_arrival_tick() -> void:
	var v: Voyage = _duel()
	_aim(v)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 9)
	assert_eq(v.get_state().balls.size(), 1)
	assert_eq(_b(v).paint_coverage, 0)
	events = SimHelpers.run_events(v, 1)
	assert_eq(v.get_state().balls.size(), 0)
	assert_eq(_b(v).paint_coverage, 25)
	assert_eq(_b(v).paint_layers, [1, 1, 1, 1, 1] as Array[int])
	var hits: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHIP_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].tick, 9)
	assert_eq(hits[0].data["ship_id"], _b(v).id)
	assert_eq(hits[0].data["shooter_captain_id"], 1)
	assert_eq(hits[0].data["coverage"], 25)
	assert_eq(hits[0].data["dropped_kind"], "")


func test_moving_target_dodges_the_ball() -> void:
	var v: Voyage = _duel()
	_aim(v)
	v.step()
	_b(v).position += Vector2(2.0, 0.0)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 9)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_SHIP_HIT).size(), 0)
	var missed: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_MISSED)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].data["reason"], CannonSystem.MISS_DODGED)
	assert_eq(_b(v).paint_coverage, 0)
	assert_eq(v.get_state().balls.size(), 0)


func test_hit_radius_is_0_6_tiles_around_the_aim_point() -> void:
	var v: Voyage = _duel()
	_aim(v)
	v.step()
	_b(v).position += Vector2(0.0, 0.59)
	SimHelpers.step_n(v, 9)
	assert_eq(_b(v).paint_coverage, 25)
	var far: Voyage = _duel()
	_aim(far)
	far.step()
	_b(far).position += Vector2(0.0, 0.61)
	SimHelpers.step_n(far, 9)
	assert_eq(_b(far).paint_coverage, 0)


func test_hit_drops_exactly_one_cargo_item_as_a_dropped_crate() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_b(v).cargo = ["wood", "fish"] as Array[String]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	assert_eq(_b(v).cargo, ["wood"] as Array[String])
	var dropped: Array[DroppedCrate] = v.get_state().dropped
	assert_eq(dropped.size(), 1)
	assert_eq(dropped[0].kind, "fish")
	assert_eq(dropped[0].source, DroppedCrate.SOURCE_SHIP)
	assert_eq(dropped[0].source_captain_id, 2)
	assert_eq(dropped[0].expires_tick, 9 + SimConstants.DROPPED_CRATE_LIFETIME_TICKS)
	assert_eq(dropped[0].id, 1)
	assert_eq(v.get_state().next_drop_id, 2)
	var hit: GameEvent = SimHelpers.of_type(events, CannonSystem.EVENT_SHIP_HIT)[0]
	assert_eq(hit.data["dropped_kind"], "fish")


func test_hit_on_an_empty_hold_drops_nothing() -> void:
	var v: Voyage = _duel()
	_aim(v)
	SimHelpers.step_n(v, 10)
	assert_eq(_b(v).paint_coverage, 25)
	assert_eq(v.get_state().dropped.size(), 0)


func test_hit_that_drenches_drops_the_last_item_then_half_of_the_rest() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_b(v).paint_coverage = 75
	for i: int in 15:
		_b(v).paint_layers.append(2)
	_b(v).cargo = ["wood", "fish", "fish"] as Array[String]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	var dropped: Array[DroppedCrate] = v.get_state().dropped
	assert_eq(dropped.size(), 2)
	assert_eq([dropped[0].kind, dropped[1].kind], ["fish", "fish"])
	assert_eq([dropped[0].id, dropped[1].id], [1, 2])
	assert_ne(dropped[0].position, dropped[1].position)
	assert_eq(dropped[0].source_captain_id, 2)
	assert_eq(_b(v).cargo, ["wood"] as Array[String])
	assert_eq(SimHelpers.of_type(events, PaintRules.EVENT_SHIP_DRENCHED).size(), 1)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_SHIP_HIT)[0].data["dropped_count"], 2)
	assert_gt(_b(v).drenched_ticks, 0)


func test_cannon_drench_stands_still_exactly_60_ticks_in_voyage_step() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_b(v).paint_coverage = 75
	for i: int in 15:
		_b(v).paint_layers.append(2)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)  # ticks 0..9, hit at 9
	assert_eq(SimHelpers.of_type(events, PaintRules.EVENT_SHIP_DRENCHED)[0].tick, 9)
	assert_eq(_b(v).drenched_ticks, SimConstants.DRENCH_TICKS)
	_b(v).path = [Vector2i(30, 2)] as Array[Vector2i]
	var start: Vector2 = _b(v).position
	events = SimHelpers.run_events(v, 60)  # ticks 10..69
	assert_eq(_b(v).position, start)
	assert_eq(_b(v).drenched_ticks, 0)
	var recovered: Array[GameEvent] = SimHelpers.of_type(events, PaintSystem.EVENT_SHIP_RECOVERED)
	assert_eq(recovered.size(), 1)
	assert_eq(recovered[0].tick, 69)
	v.step()
	assert_ne(_b(v).position, start)


func test_drenched_target_is_a_miss_and_is_not_fired_at() -> void:
	var v: Voyage = _duel()
	_aim(v)
	v.step()
	_b(v).drenched_ticks = 30
	var events: Array[GameEvent] = SimHelpers.run_events(v, 9)
	var missed: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_MISSED)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].data["reason"], CannonSystem.MISS_DRENCHED)
	assert_eq(_b(v).paint_coverage, 0)
	var fresh: Voyage = _duel()
	_aim(fresh)
	_b(fresh).drenched_ticks = 30
	fresh.step()
	assert_eq(fresh.get_state().balls.size(), 0)


func test_drenched_shooter_does_not_fire() -> void:
	var v: Voyage = _duel()
	_aim(v)
	_a(v).drenched_ticks = 30
	v.step()
	assert_eq(v.get_state().balls.size(), 0)


func test_ball_whose_target_is_gone_is_a_miss() -> void:
	var v: Voyage = _duel()
	_aim(v)
	v.step()
	v.get_state().balls[0].target_id = 4242
	var events: Array[GameEvent] = SimHelpers.run_events(v, 9)
	var missed: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_MISSED)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].data["reason"], CannonSystem.MISS_GONE)


func test_two_shooters_hit_one_target_in_ball_id_order() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(39, 0), Vector2i(39, 6)]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 7), docks,
		[SLOOP, SLOOP, SLOOP] as Array[int], 100.0)
	var a: Ship = v.get_state().first_ship_of(1)
	var b: Ship = v.get_state().first_ship_of(2)
	var c: Ship = v.get_state().first_ship_of(3)
	a.position = Vector2(15.5, 3.5)
	b.position = Vector2(20.5, 3.5)
	c.position = Vector2(25.5, 3.5)
	for shooter: Ship in [a, c]:
		shooter.target_kind = TargetCommand.KIND_SHIP
		shooter.target_id = b.id
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	var fired: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_FIRED)
	assert_eq(fired.size(), 2)
	assert_eq(fired[0].data["ship_id"], a.id)
	assert_eq(fired[1].data["ship_id"], c.id)
	assert_eq(b.paint_coverage, 50)
	assert_eq(b.paint_layers, [1, 1, 1, 1, 1, 3, 3, 3, 3, 3] as Array[int])


# --- losing the target ---

func test_target_is_lost_after_100_ticks_out_of_sight() -> void:
	var v: Voyage = _duel(8.0)
	_aim(v)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 99)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 0)
	assert_eq(_a(v).target_unseen_ticks, 99)
	events = SimHelpers.run_events(v, 1)
	var lost: Array[GameEvent] = SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST)
	assert_eq(lost.size(), 1)
	assert_eq(lost[0].tick, 99)
	assert_eq(lost[0].data["ship_id"], _a(v).id)
	assert_eq(lost[0].data["target_id"], _b(v).id)
	assert_eq(_a(v).target_kind, "")
	assert_eq(_a(v).target_unseen_ticks, 0)


func test_seeing_the_target_again_resets_the_unseen_count() -> void:
	var v: Voyage = _duel(8.0)
	_aim(v)
	SimHelpers.step_n(v, 60)
	assert_eq(_a(v).target_unseen_ticks, 60)
	_b(v).position = A_POS + Vector2(5.0, 0.0)
	v.step()
	assert_eq(_a(v).target_unseen_ticks, 0)
	assert_eq(_a(v).target_id, _b(v).id)


func test_target_is_seen_through_any_of_the_captains_ships() -> void:
	var v: Voyage = _duel(8.0)
	_aim(v)
	SimHelpers.add_ship(v, 1, Vector2i(20, 2))
	SimHelpers.step_n(v, 150)
	assert_eq(_a(v).target_id, _b(v).id)


# --- state dictionaries ---

func test_state_round_trip_with_balls_and_dropped_crates() -> void:
	var v: Voyage = _duel()
	_aim(v)
	SimHelpers.step_n(v, 3)
	DroppedCrateSystem.spawn(v.get_state(), Vector2(10.5, 1.5), "fish",
		DroppedCrate.SOURCE_MERCHANT, -1)
	var d: Dictionary = v.get_state().to_dict()
	assert_eq((d["balls"] as Array).size(), 1)
	assert_eq((d["dropped"] as Array).size(), 1)
	var back: VoyageState = VoyageState.from_dict(d)
	assert_not_null(back)
	assert_eq(back.balls.size(), 1)
	assert_eq(back.dropped.size(), 1)
	assert_eq(back.next_ball_id, 2)
	assert_eq(back.next_drop_id, 2)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))
	assert_false(StateHash.has_unsupported(d))


func test_state_from_dict_rejects_bad_balls_and_crates() -> void:
	var v: Voyage = _duel()
	_aim(v)
	SimHelpers.step_n(v, 3)
	DroppedCrateSystem.spawn(v.get_state(), Vector2(10.5, 1.5), "fish",
		DroppedCrate.SOURCE_SHIP, 2)
	var good: Dictionary = v.get_state().to_dict()
	assert_not_null(VoyageState.from_dict(good))
	var bad: Dictionary = good.duplicate(true)
	bad["balls"][0]["id"] = 5  # at or above next_ball_id
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["balls"][0]["target_kind"] = "island"
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["balls"][0].erase("to")
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["dropped"][0]["kind"] = "gold"
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["dropped"][0]["source"] = "sky"
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["next_drop_id"] = 0
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["balls"] = "none"
	assert_null(VoyageState.from_dict(bad))
	for key: String in ["balls", "dropped", "next_ball_id", "next_drop_id"]:
		bad = good.duplicate(true)
		bad.erase(key)
		assert_null(VoyageState.from_dict(bad), "missing " + key)
	bad = good.duplicate(true)
	bad["dropped"][0]["position"] = [-3.0, 1.0]
	assert_null(VoyageState.from_dict(bad))
	bad = good.duplicate(true)
	bad["dropped"][0]["position"] = [10.5, 99.0]
	assert_null(VoyageState.from_dict(bad))


func test_ship_from_dict_rejects_bad_target_fields() -> void:
	var v: Voyage = _duel()
	_a(v).target_kind = TargetCommand.KIND_SHIP
	_a(v).target_id = 4
	_a(v).reload_ticks = 12
	_a(v).target_unseen_ticks = 3
	_a(v).target_aim_offset = Vector2(1.0, 1.0)
	var good: Dictionary = _a(v).to_dict()
	var back: Ship = Ship.from_dict(good)
	assert_not_null(back)
	assert_eq(back.target_kind, "ship")
	assert_eq(back.target_id, 4)
	assert_eq(back.reload_ticks, 12)
	assert_eq(back.target_unseen_ticks, 3)
	assert_eq(back.target_aim_offset, Vector2(1.0, 1.0))
	var cases: Array[Dictionary] = [
		{"kind": "island"}, {"kind": 4}, {"reload_ticks": -1}, {"unseen_ticks": -1},
		{"aim_offset": [3.0, 0.0]}, {"aim_offset": [1.0]}, {"aim_offset": "x"},
		{"id": "x"},
	]
	for patch: Dictionary in cases:
		var bad: Dictionary = good.duplicate(true)
		for key: String in patch:
			bad["target"][key] = patch[key]
		assert_null(Ship.from_dict(bad), str(patch))
	var missing: Dictionary = good.duplicate(true)
	missing.erase("target")
	assert_null(Ship.from_dict(missing))


func test_paint_ball_round_trip_and_rejects() -> void:
	var b := PaintBall.new()
	b.id = 3
	b.shooter_ship_id = 7
	b.shooter_captain_id = 1
	b.target_id = 8
	b.from = Vector2(1.5, 2.5)
	b.to = Vector2(6.5, 2.5)
	b.fire_tick = 10
	b.arrive_tick = 19
	var back: PaintBall = PaintBall.from_dict(b.to_dict())
	assert_not_null(back)
	assert_eq(back.to_dict(), b.to_dict())
	for patch: Dictionary in [{"id": 0}, {"arrive_tick": 10}, {"fire_tick": -1},
			{"target_kind": "x"}, {"from": [1.0]}, {"shooter_ship_id": "a"}]:
		var d: Dictionary = b.to_dict()
		for key: String in patch:
			d[key] = patch[key]
		assert_null(PaintBall.from_dict(d), str(patch))


# --- determinism ---

func _exchange(offset: Vector2) -> String:
	var v: Voyage = _duel()
	var c: TargetCommand = _target_cmd(v, 1, _a(v).id, 0, _b(v).id)
	c.aim_offset = offset
	assert_true(v.submit(c))
	assert_true(v.submit(_target_cmd(v, 2, _b(v).id, 0, _a(v).id)))
	_b(v).cargo = ["wood", "fish"] as Array[String]
	SimHelpers.step_n(v, 200)
	return StateHash.of(v.get_state().to_dict())


func test_two_ship_exchange_is_deterministic() -> void:
	assert_eq(_exchange(Vector2.ZERO), _exchange(Vector2.ZERO))


func test_a_different_command_list_gives_a_different_hash() -> void:
	assert_ne(_exchange(Vector2.ZERO), _exchange(Vector2(0.0, 1.5)))
