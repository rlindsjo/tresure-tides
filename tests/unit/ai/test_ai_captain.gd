extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 7


## One captain at (0,1) on a 14x3 sea; fish crates at the given cells.
func _voyage(crates: Array[Vector2i], wrecks: Array[WreckSite] = [] as Array[WreckSite],
		duration: float = 60.0, docks: Array[Vector2i] = [Vector2i(0, 1)] as Array[Vector2i],
		width: int = 14) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(width, 3), docks)
	m.crate_points = crates
	m.wrecks = wrecks
	var classes: Array[int] = []
	for _d: Vector2i in docks:
		classes.append(SLOOP)
	return SimHelpers.quiet(Voyage.create(m, SEED, duration, classes))


func _ai(v: Voyage, captain_index: int = 0) -> AICaptain:
	var c: Captain = v.get_state().captains[captain_index]
	return AICaptain.new(c.id, c.slot, SEED, AiPath.new(v.get_state().map))


func _think(v: Voyage, ai: AICaptain) -> Array[Command]:
	var s: VoyageState = v.get_state()
	return ai.think(s.tick, Observation.build(s, ai.captain_id))


## Thinks, submits and steps for n ticks; returns every command made.
func _drive(v: Voyage, ais: Array[AICaptain], n: int) -> Array[Command]:
	var all: Array[Command] = []
	for i: int in n:
		for ai: AICaptain in ais:
			for cmd: Command in _think(v, ai):
				all.append(cmd)
				assert_true(v.submit(cmd), "command accepted by Voyage.submit")
		v.step()
	return all


func test_observation_hides_a_rival_ship_out_of_sight_and_shows_it_in_range() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(29, 1)] as Array[Vector2i]
	var v: Voyage = _voyage([] as Array[Vector2i], [] as Array[WreckSite], 60.0, docks, 30)
	var s: VoyageState = v.get_state()
	var a: int = s.captains[0].id
	assert_eq(Observation.build(s, a).other_ships.size(), 0, "rival far away is hidden")
	assert_eq(Observation.build(s, a).own_ships.size(), 1)
	s.ships[1].position = Vector2(5.5, 1.5)
	var obs: Observation = Observation.build(s, a)
	assert_eq(obs.other_ships.size(), 1, "rival in vision appears")
	assert_eq(obs.other_ships[0]["id"], s.ships[1].id)


func test_observation_omits_crates_and_wrecks_on_unrevealed_cells() -> void:
	var wreck: WreckSite = SimHelpers.wreck_site(1, Vector2i(13, 1), ["wood"] as Array[String])
	var v: Voyage = _voyage([Vector2i(3, 1), Vector2i(12, 2)] as Array[Vector2i],
		[wreck] as Array[WreckSite])
	var obs: Observation = Observation.build(v.get_state(), v.get_state().captains[0].id)
	assert_eq(obs.crates.size(), 1)
	assert_eq(obs.crates[0]["tile"], Vector2i(3, 1))
	assert_eq(obs.wrecks.size(), 0)


func test_observation_holds_no_state_references() -> void:
	var v: Voyage = _voyage([Vector2i(3, 1)] as Array[Vector2i])
	var obs: Observation = Observation.build(v.get_state(), v.get_state().captains[0].id)
	v.get_state().ships[0].cargo.append("wood")
	assert_true((obs.own_ships[0]["cargo"] as Array).is_empty(), "copy, not a reference")


func test_decisions_happen_every_ten_ticks_at_the_captain_slot_phase() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 1), Vector2i(13, 1)] as Array[Vector2i]
	var v: Voyage = _voyage([] as Array[Vector2i], [] as Array[WreckSite], 60.0, docks)
	var first: AICaptain = _ai(v, 0)
	var second: AICaptain = _ai(v, 1)
	for t: int in 40:
		assert_eq(first.is_decision_tick(t), t % 10 == 0, "slot 0 at tick %d" % t)
		assert_eq(second.is_decision_tick(t), t % 10 == 1, "slot 1 at tick %d" % t)


func test_think_returns_nothing_off_the_decision_tick() -> void:
	var v: Voyage = _voyage([Vector2i(3, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	var obs: Observation = Observation.build(v.get_state(), ai.captain_id)
	assert_eq(ai.think(5, obs).size(), 0)
	assert_eq(ai.think(10, obs).size(), 1)


func test_baseline_sails_to_the_nearest_crate_by_path_length() -> void:
	var v: Voyage = _voyage([Vector2i(9, 1), Vector2i(4, 1)] as Array[Vector2i])
	var cmds: Array[Command] = _think(v, _ai(v))
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(4, 1))


func test_commands_are_tagged_and_pass_submit() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	var cmd: SailToCommand = _think(v, ai)[0] as SailToCommand
	assert_eq(cmd.captain_id, ai.captain_id)
	assert_eq(cmd.ship_id, v.get_state().ships[0].id)
	assert_eq(cmd.tick, 0)
	assert_true(v.submit(cmd))


func test_two_ships_get_commands_per_ship_id_on_different_targets() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1), Vector2i(5, 1)] as Array[Vector2i])
	var extra: Ship = SimHelpers.add_ship(v, v.get_state().captains[0].id, Vector2i(0, 1))
	var cmds: Array[Command] = _think(v, _ai(v))
	assert_eq(cmds.size(), 2)
	assert_eq((cmds[0] as ShipCommand).ship_id, v.get_state().ships[0].id)
	assert_eq((cmds[1] as ShipCommand).ship_id, extra.id)
	assert_ne((cmds[0] as SailToCommand).target, (cmds[1] as SailToCommand).target)


func test_three_ships_each_get_their_own_command() -> void:
	# All three crates lie inside the start fog (vision reaches 5.5 tiles).
	var v: Voyage = _voyage([Vector2i(4, 0), Vector2i(5, 1), Vector2i(5, 2)] as Array[Vector2i])
	var cid: int = v.get_state().captains[0].id
	var b: Ship = SimHelpers.add_ship(v, cid, Vector2i(0, 0))
	var c: Ship = SimHelpers.add_ship(v, cid, Vector2i(0, 2))
	var cmds: Array[Command] = _think(v, _ai(v))
	var ids: Array[int] = []
	for cmd: Command in cmds:
		ids.append((cmd as ShipCommand).ship_id)
		assert_eq(cmd.captain_id, cid)
	assert_eq(ids, [v.get_state().ships[0].id, b.id, c.id] as Array[int])


func test_no_new_command_while_the_option_is_unchanged() -> void:
	# The crate is revealed at the start (within 5.5 tiles) and about 29 ticks away.
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	var cmds: Array[Command] = _drive(v, [ai] as Array[AICaptain], 25)
	assert_eq(cmds.size(), 1, "sails once and keeps going over three decisions")


func test_ship_salvaging_its_full_time_gets_no_new_command() -> void:
	var wreck: WreckSite = SimHelpers.wreck_site(1, Vector2i(5, 1), ["wood"] as Array[String])
	var v: Voyage = _voyage([] as Array[Vector2i], [wreck] as Array[WreckSite])
	var ai: AICaptain = _ai(v)
	var ship: Ship = v.get_state().ships[0]
	var salvaged: bool = false
	for i: int in 200:
		var cmds: Array[Command] = _think(v, ai)
		if ship.action_kind == Ship.ActionKind.SALVAGE:
			assert_eq(cmds.size(), 0, "no command during salvage (tick %d)" % i)
			salvaged = true
		for cmd: Command in cmds:
			v.submit(cmd)
		v.step()
	assert_true(salvaged, "the ship did salvage")


func test_baseline_reaches_a_crate_and_banks() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	_drive(v, [ai] as Array[AICaptain], 150)
	assert_eq(v.get_state().captains[0].banked_fish, 1)


func test_baseline_goes_home_when_time_is_nearly_up() -> void:
	var v: Voyage = _voyage([Vector2i(12, 1)] as Array[Vector2i])
	var s: VoyageState = v.get_state()
	s.ships[0].cargo.append("fish")
	s.ships[0].position = Vector2(8.5, 1.5)
	s.tick = s.duration_ticks - 80
	var cmds: Array[Command] = _think(v, _ai(v))
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(0, 1))


func test_baseline_goes_home_when_cargo_is_full() -> void:
	var v: Voyage = _voyage([Vector2i(12, 1)] as Array[Vector2i])
	var ship: Ship = v.get_state().ships[0]
	ship.position = Vector2(6.5, 1.5)
	for i: int in ShipClass.cargo_slots(SLOOP):
		ship.cargo.append("wood")
	var cmds: Array[Command] = _think(v, _ai(v))
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(0, 1))


func test_two_runs_with_the_same_seed_give_identical_command_lists() -> void:
	var lists: Array = []
	for run: int in 2:
		var v: Voyage = _voyage([Vector2i(4, 1), Vector2i(4, 1), Vector2i(9, 2)] as Array[Vector2i])
		SimHelpers.add_ship(v, v.get_state().captains[0].id, Vector2i(0, 1))
		var out: Array = []
		for cmd: Command in _drive(v, [_ai(v)] as Array[AICaptain], 300):
			out.append(cmd.to_dict())
		lists.append(out)
	assert_gt((lists[0] as Array).size(), 0)
	assert_eq(lists[0], lists[1])


func test_ai_seed_depends_on_sim_seed_and_captain_id() -> void:
	var path := AiPath.new(SimHelpers.map(SimHelpers.empty_sea(4, 3), [Vector2i(0, 1)] as Array[Vector2i]))
	var a := AICaptain.new(1, 0, 5, path)
	var b := AICaptain.new(1, 0, 5, path)
	var c := AICaptain.new(2, 0, 5, path)
	assert_eq(a.rng.get_state(), b.rng.get_state())
	assert_ne(a.rng.get_state(), c.rng.get_state())


func test_ai_seed_changes_with_the_sim_seed() -> void:
	var path := AiPath.new(SimHelpers.map(SimHelpers.empty_sea(4, 3), [Vector2i(0, 1)] as Array[Vector2i]))
	var five := AICaptain.new(1, 0, 5, path)
	var six := AICaptain.new(1, 0, 6, path)
	assert_ne(five.rng.get_state(), six.rng.get_state())


func test_ship_whose_order_was_cancelled_gets_one_new_order_at_the_next_decision() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	_drive(v, [ai] as Array[AICaptain], 5)
	v.get_state().ships[0].clear_order()
	var cmds: Array[Command] = _drive(v, [ai] as Array[AICaptain], 6)
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(5, 1))


func test_drenched_ships_target_stays_reserved_for_its_sibling() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1)] as Array[Vector2i])
	var cid: int = v.get_state().captains[0].id
	SimHelpers.add_ship(v, cid, Vector2i(0, 1))
	var ai: AICaptain = _ai(v)
	assert_eq(_think(v, ai).size(), 1, "the first ship takes the only crate")
	v.get_state().ships[0].drenched_ticks = 30
	v.get_state().tick = 10
	assert_eq(_think(v, ai).size(), 0, "the sibling does not take the drenched ship's crate")


func test_losing_the_only_target_while_sailing_cancels_the_order() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	_drive(v, [ai] as Array[AICaptain], 5)
	v.get_state().crates.clear()
	var cmds: Array[Command] = _drive(v, [ai] as Array[AICaptain], 6)
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is CancelCommand)
	assert_eq(v.get_state().ships[0].order_kind, Ship.OrderKind.NONE)


func test_ship_carrying_cargo_that_loses_its_only_target_sails_home() -> void:
	# Far from home with a crate next door, scoring prefers the crate; a ship
	# standing on its home dock would just bank, so it starts out at sea.
	var v: Voyage = _voyage([Vector2i(13, 1)] as Array[Vector2i])
	var ship: Ship = v.get_state().ships[0]
	ship.cargo.append("fish")
	ship.position = Vector2(12.5, 1.5)
	v.step()  # reveals the fog around the ship
	var ai: AICaptain = _ai(v)
	var first: Array[Command] = _drive(v, [ai] as Array[AICaptain], 10)
	assert_eq((first[0] as SailToCommand).target, Vector2i(13, 1), "goes for the crate first")
	v.get_state().crates.clear()
	var cmds: Array[Command] = _drive(v, [ai] as Array[AICaptain], 10)
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(0, 1))


func test_ai_draws_do_not_touch_the_simulation_rng() -> void:
	# Two equally near crates: the tie is broken by id, with no draw at all.
	var v: Voyage = _voyage([Vector2i(4, 0), Vector2i(4, 2)] as Array[Vector2i])
	var ai: AICaptain = _ai(v)
	var sim_before: int = v.get_state().rng.get_state()
	var ai_before: int = ai.rng.get_state()
	var cmds: Array[Command] = _think(v, ai)
	assert_eq(cmds.size(), 1)
	assert_eq(ai.rng.get_state(), ai_before, "scoring uses no rng")
	assert_eq(v.get_state().rng.get_state(), sim_before, "state.rng untouched")


func test_drenched_ship_gets_no_command() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1)] as Array[Vector2i])
	v.get_state().ships[0].drenched_ticks = 30
	assert_eq(_think(v, _ai(v)).size(), 0)


func test_ai_sources_do_not_reference_presentation() -> void:
	var dir: DirAccess = DirAccess.open("res://src/ai")
	assert_not_null(dir)
	for f: String in dir.get_files():
		if f.ends_with(".gd"):
			var text: String = FileAccess.get_file_as_string("res://src/ai/" + f)
			assert_false(text.contains("res://presentation"), f)
