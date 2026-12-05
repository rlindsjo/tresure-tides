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


## Runs to the end; returns hashes every 100 ticks plus the final one, and
## counts events by type into `seen`.
func _run(v: Voyage, seen: Dictionary) -> Array[String]:
	var hashes: Array[String] = []
	var state: VoyageState = v.get_state()
	while not state.ended:
		v.step()
		for e: GameEvent in v.drain_events():
			seen[e.type] = int(seen.get(e.type, 0)) + 1
		if state.tick % 100 == 0:
			hashes.append(StateHash.of(state.to_dict()))
	hashes.append(StateHash.of(state.to_dict()))
	return hashes


func test_script_exercises_every_system() -> void:
	var seen: Dictionary = {}
	_run(_voyage(), seen)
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
	var v: Voyage = _voyage()
	v.run_until_end()
	for row: Dictionary in VoyageResult.from_state(v.get_state()).rows:
		assert_gt(row["value"], 0, "captain %d banked something" % row["captain_id"])


func test_two_runs_hash_the_same_every_hundred_ticks_and_at_the_end() -> void:
	var a: Array[String] = _run(_voyage(), {})
	var b: Array[String] = _run(_voyage(), {})
	assert_eq(a.size(), 25)  # 24 checkpoints plus the final hash
	assert_eq(a, b)


func test_state_dict_is_fully_hashable() -> void:
	var v: Voyage = _voyage()
	assert_false(StateHash.has_unsupported(v.get_state().to_dict()))
	v.run_until_end()
	assert_false(StateHash.has_unsupported(v.get_state().to_dict()))


func test_snapshot_through_json_resumes_to_the_same_final_hash() -> void:
	var full: Voyage = _voyage()
	full.run_until_end()
	var expected: String = StateHash.of(full.get_state().to_dict())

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


func test_snapshot_at_every_checkpoint_resumes_identically() -> void:
	var expected: Array[String] = _run(_voyage(), {})
	for cut: int in [1, 150, 375, 750, 1225, 2399]:  # salvage, banking, claims in progress
		var w: Voyage = _voyage()
		SimHelpers.step_n(w, cut)
		var parsed: Variant = JSON.parse_string(JSON.stringify(w.get_state().to_dict(), "", true, true))
		var restored: VoyageState = VoyageState.from_dict(parsed)
		assert_not_null(restored, "restore at %d" % cut)
		Voyage.from_state(restored).run_until_end()
		assert_eq(StateHash.of(restored.to_dict()), expected[expected.size() - 1], "cut at %d" % cut)


func test_a_different_sim_seed_gives_a_different_hash() -> void:
	var a: Voyage = _voyage()
	var b: Voyage = _voyage(ScriptedVoyage.SIM_SEED + 1)
	a.run_until_end()
	b.run_until_end()
	assert_ne(StateHash.of(a.get_state().to_dict()), StateHash.of(b.get_state().to_dict()))
