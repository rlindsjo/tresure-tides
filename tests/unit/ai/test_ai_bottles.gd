extends GutTest
## M4-T7: bottles in the Observation (vision-limited) and the BOTTLE option of a
## trailing captain. Captain A's ship starts at (0,1) and sees x <= 5; captain B
## sits at (29,1). No event, no bottle spawns and no merchants unless a test adds them.

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 3
const NEAR: Vector2i = Vector2i(4, 1)
const FAR: Vector2i = Vector2i(20, 1)


func _voyage(with_spot: bool = true, event: VoyageEvent = null) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3), docks)
	if with_spot:
		m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(15, 0), Vector2i(15, 1))] \
				as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int],
		event))
	var s: VoyageState = v.get_state()
	if event == null:
		s.event = null
	s.next_bottle_tick = 1000000
	return v


## Captain A trails: B has banked enough for the gap, so CatchUp keeps it so.
func _trail(v: Voyage) -> void:
	var s: VoyageState = v.get_state()
	s.captains[1].banked_gold = 10
	s.trailing = [s.captains[0].id] as Array[int]


static func _bottle(v: Voyage, tile: Vector2i, expires_tick: int = 2000) -> Bottle:
	var s: VoyageState = v.get_state()
	var b := Bottle.new()
	b.id = s.next_bottle_id
	s.next_bottle_id += 1
	b.tile = tile
	b.expires_tick = expires_tick
	s.bottles.append(b)
	return b


func _ai(v: Voyage) -> AICaptain:
	var c: Captain = v.get_state().captains[0]
	return AICaptain.new(c.id, c.slot, SEED, AiPath.new(v.get_state().map))


func _obs(v: Voyage) -> Observation:
	var s: VoyageState = v.get_state()
	return Observation.build(s, s.captains[0].id)


func _kinds(options: Array[AiOption], kind: int) -> Array[AiOption]:
	var out: Array[AiOption] = []
	for o: AiOption in options:
		if o.kind == kind:
			out.append(o)
	return out


func _bottle_options(v: Voyage, ai: AICaptain) -> Array[AiOption]:
	var obs: Observation = _obs(v)
	return _kinds(ai.build_options(obs.own_ships[0], obs, {}), AiOption.Kind.BOTTLE)


# --- Observation ---

func test_observation_shows_a_bottle_in_sight_and_hides_one_out_of_sight() -> void:
	var v: Voyage = _voyage()
	_bottle(v, FAR)
	assert_eq(_obs(v).bottles.size(), 0, "a bottle beyond vision is not observed")
	_bottle(v, NEAR, 777)
	var obs: Observation = _obs(v)
	assert_eq(obs.bottles.size(), 1)
	assert_eq(obs.bottles[0], {"id": 2, "tile": NEAR, "expires_tick": 777})


func test_observation_lists_bottles_in_sight_by_id() -> void:
	var v: Voyage = _voyage()
	_bottle(v, Vector2i(3, 1))
	_bottle(v, Vector2i(2, 0))
	var obs: Observation = _obs(v)
	assert_eq(obs.bottles.size(), 2)
	assert_eq(obs.bottles[0]["id"], 1)
	assert_eq(obs.bottles[1]["id"], 2)


func test_bottle_inside_a_fog_bank_beyond_bank_vision_is_hidden() -> void:
	# Bank at (8,1): the bottle at (5,1) is 3 tiles from its centre, inside it.
	var v: Voyage = _voyage(true, SimHelpers.fog_event(Vector2i(8, 1), 100))
	_bottle(v, Vector2i(5, 1))
	assert_eq(_obs(v).bottles.size(), 1, "5 tiles away: seen while the bank is only planned")
	v.get_state().event.phase = VoyageEvent.PHASE_ACTIVE
	assert_eq(_obs(v).bottles.size(), 0, "5 tiles away, inside the bank: hidden")
	SimHelpers.put(v, v.get_state().captains[0].id, Vector2i(3, 1))
	assert_eq(_obs(v).bottles.size(), 1, "2 tiles away: within the bank vision")


func test_observation_exposes_the_active_fog_bank_only() -> void:
	var v: Voyage = _voyage(true, SimHelpers.fog_event(Vector2i(8, 1), 100))
	assert_true(_obs(v).fog_bank.is_empty(), "planned bank is not active")
	v.get_state().event.phase = VoyageEvent.PHASE_ACTIVE
	var obs: Observation = _obs(v)
	assert_eq(obs.fog_bank, {"cell": Vector2i(8, 1), "radius": SimConstants.FOG_BANK_RADIUS_TILES})
	assert_true(obs.in_fog_bank(Vector2(13.5, 1.5)), "boundary is inside")
	assert_false(obs.in_fog_bank(Vector2(13.6, 1.5)))
	v.get_state().event.phase = VoyageEvent.PHASE_DONE
	assert_true(_obs(v).fog_bank.is_empty(), "a finished bank is gone")


func test_observation_reports_whether_the_captain_trails() -> void:
	var v: Voyage = _voyage()
	assert_false(_obs(v).trailing)
	_trail(v)
	assert_true(_obs(v).trailing)
	var s: VoyageState = v.get_state()
	assert_false(Observation.build(s, s.captains[1].id).trailing, "the leader does not trail")


# --- BOTTLE option ---

func test_trailing_captain_sails_to_a_bottle_in_sight() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	var bottle: Bottle = _bottle(v, NEAR)
	var ai: AICaptain = _ai(v)
	var cmds: Array[Command] = ai.think(0, _obs(v))
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is SailToCommand)
	assert_eq((cmds[0] as SailToCommand).target, NEAR)
	var option: AiOption = ai.current_option(v.get_state().ships[0].id)
	assert_eq(option.kind, AiOption.Kind.BOTTLE)
	assert_eq(option.target_id, bottle.id)
	assert_eq(option.target_key(), "bottle:%d" % bottle.id)
	assert_almost_eq(option.value, OptionScorer.BOTTLE_VALUE, 1e-9)
	assert_gt(option.score, 0.0)


func test_captain_not_trailing_ignores_a_bottle_in_sight() -> void:
	var v: Voyage = _voyage()
	_bottle(v, NEAR)
	var ai: AICaptain = _ai(v)
	assert_eq(_bottle_options(v, ai).size(), 0)
	assert_eq(ai.think(0, _obs(v)).size(), 0, "nothing else to do: stays idle")


func test_trailing_captain_ignores_a_bottle_out_of_sight() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	_bottle(v, FAR)
	assert_eq(_bottle_options(v, _ai(v)).size(), 0)


func test_bottle_that_expires_before_arrival_is_skipped() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	var bottle: Bottle = _bottle(v, NEAR)
	var ai: AICaptain = _ai(v)
	var obs: Observation = _obs(v)
	var steps: int = AiPath.new(v.get_state().map).length(Vector2i(0, 1), NEAR)
	var arrive: int = ceili(float(steps) / float(obs.own_ships[0]["speed"])
			* float(SimConstants.TICKS_PER_SECOND))
	bottle.expires_tick = arrive
	assert_eq(_bottle_options(v, ai).size(), 0, "gone on the tick the ship would arrive")
	bottle.expires_tick = arrive + 1
	assert_eq(_bottle_options(v, ai).size(), 1, "one tick to spare")


func test_two_ships_do_not_chase_the_same_bottle() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	var s: VoyageState = v.get_state()
	var second: Ship = SimHelpers.add_ship(v, s.captains[0].id, Vector2i(1, 0))
	_bottle(v, NEAR)
	var ai: AICaptain = _ai(v)
	var cmds: Array[Command] = ai.think(0, _obs(v))
	var bottle_ships: int = 0
	for ship_id: int in [s.ships[0].id, second.id]:
		var option: AiOption = ai.current_option(ship_id)
		if option != null and option.kind == AiOption.Kind.BOTTLE:
			bottle_ships += 1
	assert_eq(bottle_ships, 1, "one ship takes the bottle")
	assert_eq(cmds.size(), 1, "the other has nothing to do")


func test_two_bottles_go_to_two_ships() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	var s: VoyageState = v.get_state()
	var second: Ship = SimHelpers.add_ship(v, s.captains[0].id, Vector2i(1, 0))
	_bottle(v, NEAR)
	_bottle(v, Vector2i(3, 2))
	var ai: AICaptain = _ai(v)
	assert_eq(ai.think(0, _obs(v)).size(), 2)
	var a: AiOption = ai.current_option(s.ships[0].id)
	var b: AiOption = ai.current_option(second.id)
	assert_eq(a.kind, AiOption.Kind.BOTTLE)
	assert_eq(b.kind, AiOption.Kind.BOTTLE)
	assert_ne(a.target_id, b.target_id)


func test_bottle_under_an_own_ship_with_nothing_to_reveal_is_skipped() -> void:
	var v: Voyage = _voyage(false)
	_trail(v)
	var s: VoyageState = v.get_state()
	SimHelpers.add_ship(v, s.captains[0].id, NEAR)
	_bottle(v, NEAR)
	BottleSystem.collect(s, [] as Array[GameEvent])
	assert_eq(s.bottles.size(), 1, "nothing to reveal: the sim leaves the bottle")
	assert_eq(_bottle_options(v, _ai(v)).size(), 0)


func test_trailing_ship_collects_the_bottle_and_then_scores_the_revealed_spot() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	_bottle(v, NEAR)
	var s: VoyageState = v.get_state()
	var ai: AICaptain = _ai(v)
	for i: int in 60:
		for cmd: Command in ai.think(s.tick, _obs(v)):
			assert_true(v.submit(cmd))
		v.step()
	assert_eq(s.bottles.size(), 0, "the bottle was taken")
	assert_eq(s.captains[0].known_treasure, [1] as Array[int])
	var obs: Observation = _obs(v)
	var treasure: Array[AiOption] = _kinds(ai.build_options(obs.own_ships[0], obs, {}),
			AiOption.Kind.TREASURE)
	assert_eq(treasure.size(), 1)
	assert_eq(treasure[0].target_id, 1)
	assert_gt(treasure[0].score, 0.0)


func test_bottle_with_no_time_left_to_bank_is_skipped() -> void:
	# There (5 tiles) and back home (5) at 3.5 tiles/s plus the 10 s margin is 12.86 s.
	var v: Voyage = _voyage()
	_trail(v)
	_bottle(v, Vector2i(5, 1))
	var s: VoyageState = v.get_state()
	var ai: AICaptain = _ai(v)
	s.duration_ticks = 12 * SimConstants.TICKS_PER_SECOND
	assert_eq(_bottle_options(v, ai).size(), 0, "12 s left: no time to bank afterwards")
	s.duration_ticks = 14 * SimConstants.TICKS_PER_SECOND
	assert_eq(_bottle_options(v, ai).size(), 1, "14 s left: worth the trip")


func test_bottle_held_by_a_drenched_ship_is_not_taken_by_its_sibling() -> void:
	var v: Voyage = _voyage()
	_trail(v)
	var s: VoyageState = v.get_state()
	var second: Ship = SimHelpers.add_ship(v, s.captains[0].id, Vector2i(1, 0))
	_bottle(v, NEAR)
	var ai: AICaptain = _ai(v)
	ai.think(0, _obs(v))
	var holder: Ship = s.ships[0]
	var other: Ship = second
	if ai.current_option(second.id).kind == AiOption.Kind.BOTTLE:
		holder = second
		other = s.ships[0]
	assert_eq(ai.current_option(holder.id).kind, AiOption.Kind.BOTTLE)
	holder.drenched_ticks = 100
	ai.think(AICaptain.DECISION_TICKS, _obs(v))
	assert_eq(ai.current_option(holder.id).kind, AiOption.Kind.BOTTLE, "held while drenched")
	var mine: AiOption = ai.current_option(other.id)
	assert_true(mine == null or mine.kind != AiOption.Kind.BOTTLE, "the sibling leaves it")


func test_ship_that_found_a_dead_bottle_goes_on_to_its_known_treasure() -> void:
	# Regression: with nothing left to reveal the bottle stays; the ship used to flip
	# BOTTLE <-> TREASURE between (2,1) and (3,1) and never reach the spot.
	var v: Voyage = _voyage()
	_trail(v)
	var s: VoyageState = v.get_state()
	s.captains[0].known_treasure.append(1)
	var bottle: Bottle = _bottle(v, Vector2i(2, 1))
	var ai: AICaptain = _ai(v)
	var ship: Ship = s.ships[0]
	var reached: bool = false
	for i: int in 200:
		for cmd: Command in ai.think(s.tick, _obs(v)):
			assert_true(v.submit(cmd))
		v.step()
		if ship.cell() == Vector2i(15, 1):
			reached = true
	assert_true(s.bottles.has(bottle), "nothing to reveal: the bottle stays")
	assert_true(ai.is_dead_bottle(bottle.id))
	assert_true(reached, "the ship reached the treasure access")
	assert_true(ship.action_kind == Ship.ActionKind.DIG or s.treasure[0].dug, "digging or dug")


func test_dead_bottle_is_forgotten_after_it_expires() -> void:
	var v: Voyage = _voyage(false)
	_trail(v)
	var s: VoyageState = v.get_state()
	SimHelpers.put(v, s.captains[0].id, NEAR)
	var bottle: Bottle = _bottle(v, NEAR, 50)
	var ai: AICaptain = _ai(v)
	ai.think(1, _obs(v))
	assert_true(ai.is_dead_bottle(bottle.id), "seen under an own ship, still there")
	s.tick = 50
	s.bottles.clear()  # BottleSystem.spawn expires it on this tick
	ai.think(50, _obs(v))
	assert_false(ai.is_dead_bottle(bottle.id))
