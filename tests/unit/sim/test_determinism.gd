extends GutTest
## Same seed and commands give the same state at every checkpoint, and a
## mid-voyage snapshot resumes to the same end.

## Captain 1 is digging treasure at this tick; later commands are pending.
const SNAPSHOT_TICK: int = 1600


func _voyage(seed_value: int = ScriptedVoyage.SIM_SEED) -> Voyage:
	var v: Voyage = Voyage.create(ValidMapBuilder.build(), seed_value,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES)
	for cmd: Command in ScriptedVoyage.commands():
		assert_true(v.submit(cmd))
	return v


## Baseline run of the script, done once for the whole file.
var _base_hashes: Array[String] = []
var _base_seen: Dictionary = {}
var _base_found: Dictionary = {"crate": 0, "claim": 0}
var _base_rows: Array[Dictionary] = []
var _base_unsupported: bool = true


func before_all() -> void:
	var v: Voyage = _voyage()
	_base_hashes = _run(v, _base_seen, _base_found)
	_base_rows = VoyageResult.from_state(v.get_state()).rows
	_base_unsupported = StateHash.has_unsupported(v.get_state().to_dict())


## Runs to the end; returns hashes every 100 ticks plus the final one, and
## counts events by type into `seen`. If `found` is given, also counts ticks
## where two ships both qualify for one present crate (same tile, free slot)
## and ticks where two ships finish a claim on the same island, judged from
## the state just before each step.
func _run(v: Voyage, seen: Dictionary, found: Dictionary = {}) -> Array[String]:
	var hashes: Array[String] = []
	var state: VoyageState = v.get_state()
	while not state.ended:
		if not found.is_empty():
			_note_contention(state, found)
		v.step()
		for e: GameEvent in v.drain_events():
			seen[e.type] = int(seen.get(e.type, 0)) + 1
		if state.tick % 100 == 0:
			hashes.append(StateHash.of(state.to_dict()))
	hashes.append(StateHash.of(state.to_dict()))
	return hashes


func _note_contention(s: VoyageState, found: Dictionary) -> void:
	for crate: Crate in s.crates:
		if not crate.is_present():
			continue
		var rivals: int = 0
		for ship: Ship in s.ships:
			if ship.cell() == crate.tile \
					and ship.cargo.size() < ShipClass.cargo_slots(ship.ship_class):
				rivals += 1
		if rivals >= 2:
			found["crate"] += 1
	for island: IslandClaim in s.claims:
		var finishing: int = 0
		for ship: Ship in s.ships:
			if ship.action_kind == Ship.ActionKind.CLAIM \
					and ship.action_target_id == island.island_id \
					and ship.action_progress_ticks == ClaimSystem.CLAIM_TICKS - 1 \
					and island.owner != ship.captain_id:
				finishing += 1
		if finishing >= 2:
			found["claim"] += 1


func test_script_has_a_contested_pickup_and_a_contested_claim() -> void:
	assert_gt(_base_found["crate"], 0, "two ships took the same crate on the same tick")
	assert_gt(_base_found["claim"], 0, "two ships finished the same claim on the same tick")


func test_script_exercises_every_system() -> void:
	var seen: Dictionary = _base_seen
	for type: String in [MovementSystem.EVENT_SHIP_ARRIVED, CrateSystem.EVENT_CRATE_COLLECTED,
			CrateSystem.EVENT_CRATE_SPAWNED, SalvageSystem.EVENT_WRECK_SALVAGED,
			SalvageSystem.EVENT_TREASURE_DUG, TreasureReveal.EVENT_TREASURE_REVEALED,
			ClaimSystem.EVENT_ISLAND_CLAIMED, IncomeSystem.EVENT_ISLAND_INCOME,
			BankingSystem.EVENT_ITEM_BANKED, BankingSystem.EVENT_BANKING_DONE,
			TimerSystem.EVENT_VOYAGE_ENDED]:
		assert_true(seen.has(type), "event %s occurred" % type)
	assert_false(seen.has(CommandSystem.EVENT_ORDER_REJECTED), "no order was rejected")
	assert_gt(int(seen.get(ClaimSystem.EVENT_ISLAND_CLAIMED, 0)), 4, "rival claims happened")


func test_script_gives_every_captain_banked_value() -> void:
	for row: Dictionary in _base_rows:
		assert_gt(row["value"], 0, "captain %d banked something" % row["captain_id"])


func test_two_runs_hash_the_same_every_hundred_ticks_and_at_the_end() -> void:
	var again: Array[String] = _run(_voyage(), {})
	assert_eq(again.size(), 41)  # 40 checkpoints plus the final hash
	assert_eq(again, _base_hashes)


func test_state_dict_is_fully_hashable() -> void:
	assert_false(StateHash.has_unsupported(_voyage().get_state().to_dict()))
	assert_false(_base_unsupported)


func test_snapshot_mid_dig_through_json_resumes_to_the_same_final_hash() -> void:
	var expected: String = _base_hashes[-1]
	var first: Voyage = _voyage()
	SimHelpers.step_n(first, SNAPSHOT_TICK)
	var live: VoyageState = first.get_state()
	assert_eq(live.ships[0].action_kind, Ship.ActionKind.DIG, "snapshot taken mid-dig")
	assert_gt(live.pending.size(), 0, "future commands are still pending")
	var snapshot: Dictionary = live.to_dict()
	assert_false(StateHash.has_unsupported(snapshot))
	var before: String = StateHash.of(snapshot)

	var parsed: Variant = JSON.parse_string(JSON.stringify(snapshot, "", true, true))
	assert_true(parsed is Dictionary)
	var restored: VoyageState = VoyageState.from_dict(parsed)
	assert_not_null(restored)
	assert_eq(StateHash.of(restored.to_dict()), before, "snapshot survives JSON")
	var resumed: Voyage = Voyage.from_state(restored)
	resumed.run_until_end()
	assert_eq(StateHash.of(restored.to_dict()), expected)
	# The original keeps running unaffected, too.
	first.run_until_end()
	assert_eq(StateHash.of(first.get_state().to_dict()), expected)


## Cut tick -> [ship index, the action it is in at that tick].
const CUTS: Dictionary = {
	1: [0, Ship.ActionKind.NONE],
	150: [0, Ship.ActionKind.SALVAGE],
	357: [0, Ship.ActionKind.BANK],
	750: [0, Ship.ActionKind.CLAIM],
	1600: [0, Ship.ActionKind.DIG],
	3380: [0, Ship.ActionKind.CLAIM],
	3999: [0, Ship.ActionKind.NONE],
}


func test_snapshots_cut_mid_action_resume_to_the_same_final_hash() -> void:
	var expected: Array[String] = _base_hashes
	for cut: int in CUTS:
		var w: Voyage = _voyage()
		SimHelpers.step_n(w, cut)
		var live: Dictionary = w.get_state().to_dict()
		assert_false(StateHash.has_unsupported(live), "hashable at %d" % cut)
		var ship: Ship = w.get_state().ships[CUTS[cut][0]]
		assert_eq(ship.action_kind, CUTS[cut][1], "ship action at cut %d" % cut)
		var parsed: Variant = JSON.parse_string(JSON.stringify(live, "", true, true))
		var restored: VoyageState = VoyageState.from_dict(parsed)
		assert_not_null(restored, "restore at %d" % cut)
		Voyage.from_state(restored).run_until_end()
		assert_eq(StateHash.of(restored.to_dict()), expected[expected.size() - 1], "cut at %d" % cut)


func test_a_different_sim_seed_gives_a_different_hash() -> void:
	var other: Voyage = _voyage(ScriptedVoyage.SIM_SEED + 1)
	other.run_until_end()
	assert_ne(StateHash.of(other.get_state().to_dict()), _base_hashes[-1])


func _generated(captains: int) -> Voyage:
	var v: Voyage = Voyage.create_from_seed(31, 9, captains,
		ScriptedVoyage.GENERATED_DURATION_SECONDS,
		ScriptedVoyage.GENERATED_SHIP_CLASSES.slice(0, captains))
	assert_not_null(v)
	for cmd: Command in ScriptedVoyage.generated_commands(v.get_state().map):
		assert_true(v.submit(cmd))
	return v


func test_generated_three_captain_map_runs_twice_to_the_same_hashes() -> void:
	var seen: Dictionary = {}
	var a: Array[String] = _run(_generated(3), seen)
	assert_eq(a, _run(_generated(3), {}))
	assert_true(seen.has(BankingSystem.EVENT_ITEM_BANKED))
	assert_true(seen.has(ClaimSystem.EVENT_ISLAND_CLAIMED))
	assert_true(seen.has(CrateSystem.EVENT_CRATE_COLLECTED))


func _two_ships_fetching() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[Vector2i(0, 0), Vector2i(0, 2)] as Array[Vector2i])
	var site: BeachCrateSite = SimHelpers.beach_crate_site(0, Vector2i(5, 0), Vector2i(5, 1))
	site.boat_tiles = 1  # a wood crate must be rowed to (state round trip requires it)
	m.beach_crates = [site] as Array[BeachCrateSite]
	m.crate_points = [Vector2i(3, 1)] as Array[Vector2i]
	var v: Voyage = Voyage.create(m, 3, 60.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	for captain_id: int in [1, 2]:
		v.submit(SimHelpers.work(v, captain_id, 0, WorkSiteCommand.KIND_CRATE, 1))
	return v


func test_two_ships_fetching_on_one_landing_are_deterministic_and_snapshot_safe() -> void:
	var a: Voyage = _two_ships_fetching()
	var b: Voyage = _two_ships_fetching()
	var half: Voyage = _two_ships_fetching()
	a.run_until_end()
	b.run_until_end()
	assert_eq(StateHash.of(a.get_state().to_dict()), StateHash.of(b.get_state().to_dict()))
	SimHelpers.step_n(half, 100)  # both ships have arrived and one is fetching
	var restored: VoyageState = VoyageState.from_dict(JSON.parse_string(
		JSON.stringify(half.get_state().to_dict(), "", true, true)))
	assert_not_null(restored)
	Voyage.from_state(restored).run_until_end()
	assert_eq(StateHash.of(restored.to_dict()), StateHash.of(a.get_state().to_dict()))
	var wood: int = 0
	for ship: Ship in a.get_state().ships:
		wood += ship.cargo.count("wood")
	assert_gt(wood, 0, "the crate was fetched")


func test_generated_map_snapshot_through_json_resumes_to_the_same_final_hash() -> void:
	var expected: Array[String] = _run(_generated(3), {})
	for cut: int in [700, 2600, 4400]:
		var v: Voyage = _generated(3)
		SimHelpers.step_n(v, cut)
		var snapshot: Dictionary = v.get_state().to_dict()
		assert_false(StateHash.has_unsupported(snapshot))
		var restored: VoyageState = VoyageState.from_dict(
			JSON.parse_string(JSON.stringify(snapshot, "", true, true)))
		assert_not_null(restored, "restore at %d" % cut)
		Voyage.from_state(restored).run_until_end()
		assert_eq(StateHash.of(restored.to_dict()), expected[-1], "cut at %d" % cut)
