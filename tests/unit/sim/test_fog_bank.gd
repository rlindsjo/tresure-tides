extends GutTest
## Fog bank event (spec M4 T4). Bank centre is cell (20, 12), so (20.5, 12.5), radius 5.

const SLOOP: int = ShipClass.Kind.SLOOP
const CENTRE: Vector2 = Vector2(20.5, 12.5)


func _voyage(start: int = 0) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(39, 23)]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 24), docks)
	var v: Voyage = Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int],
		SimHelpers.fog_event(Vector2i(20, 12), start))
	return SimHelpers.quiet(v)


## The same voyage with the bank already active (state edited, no steps).
func _active() -> Voyage:
	var v: Voyage = _voyage(100)
	v.get_state().event.phase = VoyageEvent.PHASE_ACTIVE
	return v


func _place(v: Voyage, captain_id: int, pos: Vector2) -> void:
	v.get_state().first_ship_of(captain_id).position = pos


func _revealed_count(s: VoyageState, captain_id: int) -> int:
	var n: int = 0
	for f: int in s.get_captain(captain_id).fog:
		n += f
	return n


# --- apothem ---

func test_apothem_is_small_inside_and_normal_outside_active_bank() -> void:
	var s: VoyageState = _active().get_state()
	assert_eq(FogBank.apothem_for(s, CENTRE), SimConstants.FOG_BANK_VISION)
	assert_eq(FogBank.apothem_for(s, CENTRE + Vector2(2.0, 1.0)), SimConstants.FOG_BANK_VISION)
	assert_eq(FogBank.apothem_for(s, Vector2(40.0, 5.0)), FogSystem.VISION_RADIUS)


func test_apothem_radius_boundary_is_inclusive() -> void:
	var s: VoyageState = _active().get_state()
	assert_true(FogBank.contains(s, CENTRE + Vector2(5.0, 0.0)))
	assert_eq(FogBank.apothem_for(s, CENTRE + Vector2(5.0, 0.0)), SimConstants.FOG_BANK_VISION)
	assert_false(FogBank.contains(s, CENTRE + Vector2(5.01, 0.0)))
	assert_eq(FogBank.apothem_for(s, CENTRE + Vector2(5.01, 0.0)), FogSystem.VISION_RADIUS)
	assert_true(FogBank.contains(s, CENTRE + Vector2(0.0, -5.0)))
	assert_false(FogBank.contains(s, CENTRE + Vector2(3.6, 3.6)))  # 5.09 away diagonally


func test_planned_and_done_bank_has_no_effect() -> void:
	var v: Voyage = _voyage(100)
	assert_eq(FogBank.apothem_for(v.get_state(), CENTRE), FogSystem.VISION_RADIUS)
	v.get_state().event.phase = VoyageEvent.PHASE_DONE
	assert_eq(FogBank.apothem_for(v.get_state(), CENTRE), FogSystem.VISION_RADIUS)


func test_in_vision_scales_the_octagon_with_the_apothem() -> void:
	assert_true(FogSystem.in_vision(Vector2(2.5, 0.0), 2.5))
	assert_false(FogSystem.in_vision(Vector2(2.51, 0.0), 2.5))
	assert_true(FogSystem.in_vision(Vector2(1.7, 1.7), 2.5))
	assert_false(FogSystem.in_vision(Vector2(1.8, 1.8), 2.5))  # sum 3.6 > 2.5 * sqrt(2)


## Steps until state.tick == tick, clears captain 1's fog, runs that one step and
## returns how many tiles it revealed.
func _revealed_on_step(v: Voyage, tick: int) -> int:
	while v.get_state().tick < tick:
		v.step()
	v.get_state().get_captain(1).fog.fill(0)
	v.step()
	return _revealed_count(v.get_state(), 1)


# --- reveal ---

func test_stepped_effect_window_is_start_plus_one_to_end_minus_one() -> void:
	var v: Voyage = _voyage(100)
	_place(v, 1, CENTRE)
	var end_tick: int = v.get_state().event.end_tick
	var normal: int = _revealed_on_step(v, 99)
	assert_eq(_revealed_on_step(v, 100), normal, "start_tick: fog runs before the event starts")
	assert_eq(_revealed_on_step(v, 101), 21, "start_tick + 1: shrunk")
	assert_eq(_revealed_on_step(v, end_tick - 1), 21, "end_tick - 1: still shrunk")
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_DONE)
	assert_eq(_revealed_on_step(v, end_tick), normal, "end_tick: normal again")
	assert_gt(normal, 21)


func test_reveal_shrinks_while_inside_the_bank_and_reverts_after() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, CENTRE)
	s.get_captain(1).fog.fill(0)
	FogSystem.run(s, [] as Array[GameEvent])
	var inside: int = _revealed_count(s, 1)
	s.event.phase = VoyageEvent.PHASE_DONE
	s.get_captain(1).fog.fill(0)
	FogSystem.run(s, [] as Array[GameEvent])
	var after: int = _revealed_count(s, 1)
	assert_gt(inside, 0)
	assert_lt(inside, after)
	assert_eq(inside, 21, "5x5 tiles minus the four cut corners of the 2.5 octagon")


func test_ship_outside_does_not_reveal_bank_cells_beyond_the_bank_vision() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, Vector2(14.0, 12.5))
	s.get_captain(1).fog.fill(0)
	FogSystem.run(s, [] as Array[GameEvent])
	assert_true(Visibility.is_revealed(s, 1, Vector2i(11, 12)), "outside the bank, normal vision")
	assert_true(Visibility.is_revealed(s, 1, Vector2i(16, 12)), "in the bank, within 2.5")
	assert_false(Visibility.is_revealed(s, 1, Vector2i(18, 12)), "in the bank, beyond 2.5")


func test_fog_already_revealed_stays_revealed() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, Vector2(14.0, 12.5))
	s.get_captain(1).fog.fill(0)
	s.event.phase = VoyageEvent.PHASE_DONE
	FogSystem.run(s, [] as Array[GameEvent])
	assert_true(Visibility.is_revealed(s, 1, Vector2i(18, 12)))
	s.event.phase = VoyageEvent.PHASE_ACTIVE
	FogSystem.run(s, [] as Array[GameEvent])
	assert_true(Visibility.is_revealed(s, 1, Vector2i(18, 12)))


# --- visibility ---

func test_rival_inside_the_bank_is_hidden_at_4_tiles_and_visible_at_2() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 2, Vector2(16.0, 12.5))  # 4.5 from the centre: inside
	_place(v, 1, Vector2(12.0, 12.5))  # outside the bank, 4 tiles away
	assert_false(FogBank.contains(s, s.first_ship_of(1).position))
	assert_false(Visibility.can_see(s, 1, s.first_ship_of(2).position))
	_place(v, 1, Vector2(14.0, 12.5))  # 2 tiles away
	assert_true(Visibility.can_see(s, 1, s.first_ship_of(2).position))


func test_rival_is_visible_at_4_tiles_without_the_bank() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	s.event.phase = VoyageEvent.PHASE_DONE
	_place(v, 2, Vector2(16.0, 12.5))
	_place(v, 1, Vector2(12.0, 12.5))
	assert_true(Visibility.can_see(s, 1, s.first_ship_of(2).position))


func test_observer_inside_the_bank_sees_little() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, Vector2(18.0, 12.5))
	assert_true(Visibility.can_see(s, 1, Vector2(20.0, 12.5)))
	assert_false(Visibility.can_see(s, 1, Vector2(21.0, 12.5)), "3 tiles away, inside the bank")
	assert_false(Visibility.can_see(s, 1, Vector2(13.0, 12.5)), "5 tiles away, outside the bank")
	assert_true(Visibility.can_see(s, 1, Vector2(16.0, 12.5)), "2 tiles away, outside the bank")


func test_own_ship_inside_the_bank_is_always_visible_to_its_captain() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, CENTRE)
	assert_true(Visibility.can_see(s, 1, CENTRE))
	assert_true(s.first_ship_of(1) in Visibility.visible_ships(s, 1))


func test_the_bank_rule_applies_to_any_target_position() -> void:
	# Merchants, crates, wrecks and dropped crates all go through can_see(position).
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 1, Vector2(12.0, 12.5))
	assert_false(Visibility.can_see(s, 1, Vector2(16.0, 12.5)), "inside the bank, 4 away")
	assert_true(Visibility.can_see(s, 1, Vector2(15.4, 12.5)), "outside the bank, 3.4 away")
	assert_true(Visibility.can_see(s, 1, Vector2(11.0, 8.5)), "outside the bank")


func test_observation_hides_a_rival_inside_the_bank() -> void:
	var v: Voyage = _active()
	var s: VoyageState = v.get_state()
	_place(v, 2, Vector2(16.0, 12.5))
	_place(v, 1, Vector2(12.0, 12.5))
	assert_eq(Observation.build(s, 1).other_ships.size(), 0)
	_place(v, 1, Vector2(14.0, 12.5))
	assert_eq(Observation.build(s, 1).other_ships.size(), 1)


func test_target_is_lost_after_100_ticks_when_it_enters_the_bank() -> void:
	var v: Voyage = _voyage(0)
	var a: Ship = v.get_state().first_ship_of(1)
	var b: Ship = v.get_state().first_ship_of(2)
	a.position = Vector2(11.0, 12.5)
	b.position = Vector2(14.5, 12.5)  # outside the bank, 3.5 away: seen
	a.target_kind = TargetCommand.KIND_SHIP
	a.target_id = b.id
	SimHelpers.step_n(v, 1)  # the bank becomes active on tick 0
	b.position = Vector2(16.0, 12.5)  # now inside the bank, 5 away: hidden
	var events: Array[GameEvent] = SimHelpers.run_events(v, 99)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 0)
	events = SimHelpers.run_events(v, 2)
	assert_eq(SimHelpers.of_type(events, CannonSystem.EVENT_TARGET_LOST).size(), 1)
	assert_eq(a.target_kind, "")
