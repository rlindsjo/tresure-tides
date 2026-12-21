extends GutTest
## M4-T7: the AI and the M4 events. Fog bank: a ship keeps its course to a static
## target hidden by the bank. Treasure reveal: the revealed spot is scored on the
## next decision. Determinism of a whole AI voyage with bottles and a forced event.

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 3


## Captain A's ship at (0,1), captain B at (29,1); no bottle spawns, no merchants.
func _voyage(event: VoyageEvent, crates: Array[Vector2i] = [] as Array[Vector2i],
		with_spot: bool = false) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3), docks)
	m.crate_points = crates
	if with_spot:
		m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(15, 0), Vector2i(15, 1))] \
				as Array[TreasureSite]
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int],
		event))
	v.get_state().next_bottle_tick = 1000000
	return v


func _ai(v: Voyage) -> AICaptain:
	var c: Captain = v.get_state().captains[0]
	return AICaptain.new(c.id, c.slot, SEED, AiPath.new(v.get_state().map))


func _obs(v: Voyage) -> Observation:
	var s: VoyageState = v.get_state()
	return Observation.build(s, s.captains[0].id)


## Thinks on the current tick, submits, then steps `n` ticks. Returns the commands.
func _decide(v: Voyage, ai: AICaptain, n: int = AICaptain.DECISION_TICKS) -> Array[Command]:
	var cmds: Array[Command] = ai.think(v.get_state().tick, _obs(v))
	for cmd: Command in cmds:
		assert_true(v.submit(cmd))
	SimHelpers.step_n(v, n)
	return cmds


func _bottle(v: Voyage, tile: Vector2i) -> Bottle:
	var s: VoyageState = v.get_state()
	var b := Bottle.new()
	b.id = s.next_bottle_id
	s.next_bottle_id += 1
	b.tile = tile
	b.expires_tick = 2000
	s.bottles.append(b)
	return b


# --- fog bank: keep course ---

func test_ship_keeps_course_to_a_crate_hidden_by_the_fog_bank() -> void:
	# Existing behaviour, proved here: a revealed crate out of sight counts as present.
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(7, 1), 5), [Vector2i(5, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	var ship_id: int = v.get_state().ships[0].id
	var first: Array[Command] = _decide(v, ai)
	assert_eq(first.size(), 1)
	assert_eq((first[0] as SailToCommand).target, Vector2i(5, 1))
	assert_true(v.get_state().event.is_active())
	var obs: Observation = _obs(v)
	assert_false(Visibility.can_see(v.get_state(), obs.captain_id, Vector2(5.5, 1.5)),
			"the crate is hidden by the bank")
	assert_eq(obs.crates.size(), 1)
	assert_eq(_decide(v, ai).size(), 0, "no new order")
	assert_eq(ai.current_option(ship_id).kind, AiOption.Kind.CRATE)
	assert_true(v.get_state().ships[0].order_kind != Ship.OrderKind.NONE, "still sailing")


func test_trailing_ship_keeps_course_to_a_bottle_hidden_by_the_fog_bank() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(7, 1), 5), [] as Array[Vector2i], true)
	var s: VoyageState = v.get_state()
	s.captains[1].banked_gold = 10
	s.trailing = [s.captains[0].id] as Array[int]
	var bottle: Bottle = _bottle(v, Vector2i(5, 1))
	var ai: AICaptain = _ai(v)
	var first: Array[Command] = _decide(v, ai)
	assert_eq((first[0] as SailToCommand).target, Vector2i(5, 1))
	assert_eq(_obs(v).bottles.size(), 0, "the bottle is hidden by the bank")
	assert_eq(_decide(v, ai).size(), 0, "no new order: keeps course")
	var option: AiOption = ai.current_option(s.ships[0].id)
	assert_eq(option.kind, AiOption.Kind.BOTTLE)
	assert_eq(option.target_id, bottle.id)
	for i: int in 40:
		_decide(v, ai, 1)
	assert_eq(s.bottles.size(), 0, "the ship reached and took the bottle")
	assert_true(s.captains[0].known_treasure.has(1))


func test_kept_bottle_is_dropped_once_the_ship_is_close_and_it_is_gone() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(7, 1), 5), [] as Array[Vector2i], true)
	var s: VoyageState = v.get_state()
	s.captains[1].banked_gold = 10
	s.trailing = [s.captains[0].id] as Array[int]
	var bottle: Bottle = _bottle(v, Vector2i(5, 1))
	var ai: AICaptain = _ai(v)
	_decide(v, ai)
	var view: Dictionary = {"id": bottle.id, "tile": bottle.tile, "expires_tick": bottle.expires_tick}
	assert_true(ai.kept_bottle(view, _obs(v)), "hidden in the bank, still kept")
	s.bottles.clear()  # a rival took it out of sight
	SimHelpers.put(v, s.captains[0].id, Vector2i(3, 1))
	assert_false(ai.kept_bottle(view, _obs(v)), "within the bank vision it would be seen")


func test_kept_bottle_needs_an_active_bank_a_chosen_option_and_time_left() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(7, 1), 5), [] as Array[Vector2i], true)
	var s: VoyageState = v.get_state()
	s.captains[1].banked_gold = 10
	s.trailing = [s.captains[0].id] as Array[int]
	var bottle: Bottle = _bottle(v, Vector2i(5, 1))
	var ai: AICaptain = _ai(v)
	var view: Dictionary = {"id": bottle.id, "tile": bottle.tile, "expires_tick": bottle.expires_tick}
	s.event.phase = VoyageEvent.PHASE_ACTIVE
	assert_false(ai.kept_bottle(view, _obs(v)), "not chosen by any ship")
	s.event.phase = VoyageEvent.PHASE_PLANNED
	_decide(v, ai)
	assert_true(ai.kept_bottle(view, _obs(v)))
	view["expires_tick"] = s.tick
	assert_false(ai.kept_bottle(view, _obs(v)), "expired")
	view["expires_tick"] = 2000
	s.event.phase = VoyageEvent.PHASE_DONE
	assert_false(ai.kept_bottle(view, _obs(v)), "no bank: out of sight is gone")
	view["tile"] = Vector2i(20, 1)
	s.event.phase = VoyageEvent.PHASE_ACTIVE
	assert_false(ai.kept_bottle(view, _obs(v)), "outside the bank")


func test_bottle_hidden_without_a_fog_bank_is_dropped() -> void:
	var v: Voyage = _voyage(null, [] as Array[Vector2i], true)
	var s: VoyageState = v.get_state()
	s.event = null
	s.captains[1].banked_gold = 10
	s.trailing = [s.captains[0].id] as Array[int]
	_bottle(v, Vector2i(5, 1))
	var ai: AICaptain = _ai(v)
	_decide(v, ai)
	s.bottles.clear()
	var cmds: Array[Command] = _decide(v, ai)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is CancelCommand, "the target is gone: stop")
	assert_eq(ai.current_option(s.ships[0].id).kind, AiOption.Kind.IDLE)


# --- treasure reveal ---

func test_spot_revealed_by_the_event_is_scored_on_the_next_decision() -> void:
	var v: Voyage = _voyage(SimHelpers.reveal_event(1), [] as Array[Vector2i], true)
	var s: VoyageState = v.get_state()
	var ai: AICaptain = _ai(v)
	var obs: Observation = _obs(v)
	assert_eq(obs.treasure.size(), 0, "unknown before the event")
	SimHelpers.step_n(v, 2)
	assert_eq(s.captains[0].known_treasure, [1] as Array[int])
	obs = _obs(v)
	assert_eq(obs.treasure.size(), 1)
	var found: AiOption = null
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.TREASURE and o.target_id == 1:
			found = o
	assert_not_null(found, "the revealed spot is an option")
	assert_gt(found.score, 0.0)
	SimHelpers.step_n(v, AICaptain.DECISION_TICKS - 2)
	var cmds: Array[Command] = ai.think(s.tick, _obs(v))
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is WorkSiteCommand, "orders the dig")
	assert_eq([(cmds[0] as WorkSiteCommand).site_kind, (cmds[0] as WorkSiteCommand).site_id],
		["treasure", 1])


# --- determinism ---

## The M3 AI voyage map with a forced event; captain 1 (an AI) trails from the
## start because everybody else has banked 20 gold, so bottles come its way.
func _event_voyage(event: VoyageEvent) -> AiVoyage:
	var map: SeaMap = Replay.build_map_from(AiVoyageScript.map_source())
	var v: Voyage = Voyage.create(map, AiVoyageScript.SIM_SEED, 300.0,
		AiVoyageScript.SHIP_CLASSES, event)
	for c: Captain in v.get_state().captains:
		if c.slot != 1:
			c.banked_gold = 20
	return AiVoyage.around(v, AiVoyageScript.setup(), AiVoyageScript.SIM_SEED)


## A fog bank on the first sailable cell, row-major, at least 8 tiles from every dock.
func _bank_cell(map: SeaMap) -> Vector2i:
	for y: int in map.height:
		for x: int in map.width:
			var ok: bool = map.is_sailable(Vector2i(x, y))
			for d: Vector2i in map.home_docks:
				if Vector2(d).distance_to(Vector2(x, y)) < 8.0:
					ok = false
			if ok:
				return Vector2i(x, y)
	return Vector2i.ZERO


func _hashes(event_factory: Callable, ticks: int) -> Array[String]:
	var av: AiVoyage = _event_voyage(event_factory.call())
	var out: Array[String] = []
	for i: int in ticks:
		av.step()
		if i % 200 == 199:
			out.append(StateHash.of(av.voyage.get_state().to_dict()))
	assert_eq(av.refused_ai_commands, 0)
	return out


func test_ai_voyage_with_bottles_and_a_fog_bank_is_deterministic() -> void:
	var map: SeaMap = Replay.build_map_from(AiVoyageScript.map_source())
	var cell: Vector2i = _bank_cell(map)
	var make: Callable = func() -> VoyageEvent: return SimHelpers.fog_event(cell, 700)
	var a: Array[String] = _hashes(make, 1600)
	var b: Array[String] = _hashes(make, 1600)
	assert_eq(a.size(), 8)
	assert_eq(a, b)


func test_trailing_ai_chooses_a_bottle_and_scores_the_event_spot_in_a_voyage() -> void:
	var av: AiVoyage = _event_voyage(SimHelpers.reveal_event(700))
	var s: VoyageState = av.voyage.get_state()
	var trailer: AICaptain = av.ai_captain(s.captains[1].id)
	var known_before: Array[int] = []
	var chose_bottle: bool = false
	for i: int in 1600:
		if s.tick == 700:
			known_before = s.get_captain(trailer.captain_id).known_treasure.duplicate()
		av.step()
		if s.tick == 701:
			_assert_event_spot_is_scored(s, trailer, known_before)
		for ship: Ship in s.ships_of(trailer.captain_id):
			var o: AiOption = trailer.current_option(ship.id)
			if o != null and o.kind == AiOption.Kind.BOTTLE:
				chose_bottle = true
	assert_true(s.trailing.has(trailer.captain_id))
	assert_true(chose_bottle, "the trailing AI went for a bottle")
	assert_eq(av.refused_ai_commands, 0)
	var again: AiVoyage = _event_voyage(SimHelpers.reveal_event(700))
	for i: int in 1600:
		again.step()
	assert_eq(StateHash.of(again.voyage.get_state().to_dict()), StateHash.of(s.to_dict()),
			"same voyage, same hash")


## The spot the reveal event gave the captain is a positive TREASURE option of its first ship.
func _assert_event_spot_is_scored(s: VoyageState, ai: AICaptain, known_before: Array[int]) -> void:
	var revealed: int = -1
	for id: int in s.get_captain(ai.captain_id).known_treasure:
		if not known_before.has(id):
			revealed = id
	assert_ne(revealed, -1, "the event revealed a spot")
	var obs: Observation = Observation.build(s, ai.captain_id)
	var found: AiOption = null
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.TREASURE and o.target_id == revealed:
			found = o
	assert_not_null(found, "the revealed spot is a TREASURE option")
	if found != null:
		assert_gt(found.score, 0.0)
