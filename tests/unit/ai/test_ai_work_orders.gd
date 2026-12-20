extends GutTest
## M2e: the AI orders loot with WorkSiteCommand, scores it from the planned stop,
## and never resends or restarts an order for a site a ship already works.

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 5
const CLOSE_CELL: Vector2i = Vector2i(3, 2)
const FAR_CELL: Vector2i = Vector2i(22, 14)
const WRECK_STOP: Vector2i = Vector2i(10, 3)


## Ring island (x 8..13, y 5..8) with one wreck at (10,5); two sloops, captain 1 is the AI.
func _voyage() -> Voyage:
	var m: SeaMap = MapFixtures.ring_island([Vector2i(1, 14), Vector2i(22, 1)] as Array[Vector2i])
	var w: WreckSite = SimHelpers.wreck_site(1, Vector2i(10, 5), ["wood"] as Array[String], 2,
		false, WRECK_STOP)
	w.boat_tiles = 1
	m.wrecks = [w] as Array[WreckSite]
	return SimHelpers.quiet(Voyage.create(m, 1, 120.0, [SLOOP, SLOOP] as Array[int]))


func _ai(v: Voyage) -> AICaptain:
	var c: Captain = v.get_state().captains[0]
	return AICaptain.new(c.id, c.slot, SEED, AiPath.new(v.get_state().map))


## Reveals the whole map and steps to a tick on which captain 1 decides.
func _ready_to_decide(v: Voyage) -> void:
	v.get_state().captains[0].fog.fill(1)
	while v.get_state().tick % AICaptain.DECISION_TICKS != 0 or v.get_state().tick == 0:
		v.step()
		v.get_state().captains[0].fog.fill(1)


func _obs(v: Voyage) -> Observation:
	var s: VoyageState = v.get_state()
	return Observation.build(s, s.captains[0].id)


func _wreck_option(ai: AICaptain, v: Voyage) -> AiOption:
	var obs: Observation = _obs(v)
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		if o.kind == AiOption.Kind.WRECK:
			return o
	return null


func test_ai_sends_work_site_order_for_loot_options() -> void:
	var v: Voyage = _voyage()
	SimHelpers.put(v, 1, CLOSE_CELL)
	_ready_to_decide(v)
	var cmds: Array[Command] = _ai(v).think(v.get_state().tick, _obs(v))
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is WorkSiteCommand)
	assert_eq([(cmds[0] as WorkSiteCommand).site_kind, (cmds[0] as WorkSiteCommand).site_id],
		["wreck", 1])
	assert_true(v.submit(cmds[0]))


func test_ai_does_not_resend_to_a_ship_already_working_the_site() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	_ready_to_decide(v)
	var ai: AICaptain = _ai(v)
	for cmd: Command in ai.think(v.get_state().tick, _obs(v)):
		v.submit(cmd)
	v.step()
	assert_not_null(ship.work, "the order planned the site")
	var resent: int = 0
	for i: int in 400:
		for cmd: Command in ai.think(v.get_state().tick, _obs(v)):
			if cmd is WorkSiteCommand:
				resent += 1
		v.step()
	assert_eq(resent, 0, "no second work order for the site")
	assert_gt(v.get_state().ships[0].cargo.size() + v.get_state().captains[0].banked_gold, 0,
		"the wreck was salvaged")


func test_ai_progress_survives_repeated_decisions() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	_ready_to_decide(v)
	var ai: AICaptain = _ai(v)
	var salvaging: bool = false
	var last: int = 0
	var restarts: int = 0
	for i: int in 600:
		for cmd: Command in ai.think(v.get_state().tick, _obs(v)):
			v.submit(cmd)
		v.step()
		if ship.action_kind == Ship.ActionKind.SALVAGE:
			salvaging = true
			if ship.action_progress_ticks < last:
				restarts += 1
			last = ship.action_progress_ticks
	assert_true(salvaging, "a salvage ran")
	assert_eq(restarts, 0, "the salvage progress never went backwards")


func test_same_as_compares_work_options_by_site_not_cell() -> void:
	var a := AiOption.make(AiOption.Kind.WRECK, Vector2i(4, 4), 7, 1)
	var b := AiOption.make(AiOption.Kind.WRECK, Vector2i(9, 9), 7, 1)
	a.work_kind = "wreck"
	b.work_kind = "wreck"
	assert_true(a.same_as(b), "same site, different plan stop")
	b.target_id = 8
	assert_false(a.same_as(b), "another site")
	var c := AiOption.make(AiOption.Kind.BOTTLE, Vector2i(4, 4), 7, 1)
	var d := AiOption.make(AiOption.Kind.BOTTLE, Vector2i(9, 9), 7, 1)
	assert_false(c.same_as(d), "non-work options still compare the cell")


func test_ai_work_time_uses_the_planned_boat_and_walk() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, FAR_CELL)
	_ready_to_decide(v)
	var far: AiOption = _wreck_option(_ai(v), v)
	assert_not_null(far)
	assert_eq(far.cell, WRECK_STOP, "far: the reference stop")
	ship.position = Vector2(CLOSE_CELL) + Vector2(0.5, 0.5)
	v.get_state().captains[0].fog.fill(1)
	var close: AiOption = _wreck_option(_ai(v), v)
	assert_not_null(close)
	var stop: Vector2i = close.cell
	var plan: BeachOption = null
	for o: BeachOption in BeachPlanner.candidates(v.get_state().map, Vector2i(10, 5), 0, 0, {}, true):
		if o.stop == stop:
			plan = o
	assert_not_null(plan, "the option cell is a candidate stop")
	assert_eq(close.work_kind, "wreck")


func test_observation_exposes_each_own_ships_work_plan() -> void:
	var v: Voyage = _voyage()
	var ship: Ship = SimHelpers.put(v, 1, CLOSE_CELL)
	v.step()
	var obs: Observation = _obs(v)
	assert_eq(obs.own_ships[0]["work_kind"], "")
	assert_eq(obs.own_ships[0]["work_id"], -1)
	SimHelpers.order_work(v, ship, "wreck", 1)
	v.step()
	obs = _obs(v)
	assert_eq(obs.own_ships[0]["work_kind"], "wreck")
	assert_eq(obs.own_ships[0]["work_id"], 1)
