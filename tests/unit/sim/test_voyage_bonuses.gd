extends GutTest
## VoyageBonuses: shape, validation, scaling, serialisation in the state and in
## replays, and determinism with bonuses (docs/specs/m5.md "Effects on a voyage").

const FULL: Dictionary = {
	"vision_bonus": 2, "trade_fee_percent": 150, "clean_ticks": 20,
	"buyable_classes": ["sloop", "brigantine", "galleon"], "start_map_pieces": 1,
	"reload_percent": 70, "salvage_percent": 55, "claim_percent": 55,
}


func _with(key: String, value: Variant) -> Dictionary:
	var d: Dictionary = VoyageBonuses.defaults()
	d[key] = value
	return d


# --- shape and validation ---

func test_defaults_match_todays_rules() -> void:
	var d: Dictionary = VoyageBonuses.defaults()
	assert_eq(d["vision_bonus"], 0)
	assert_eq(d["trade_fee_percent"], 100)
	assert_eq(d["clean_ticks"], SimConstants.CLEAN_TICKS * 100 / SimConstants.CLEAN_POINTS)
	assert_eq(d["buyable_classes"], ["sloop"])
	assert_eq(d["start_map_pieces"], 0)
	assert_eq([d["reload_percent"], d["salvage_percent"], d["claim_percent"]], [100, 100, 100])
	assert_true(VoyageBonuses.is_valid(d))
	assert_true(VoyageBonuses.is_default(d))
	assert_true(VoyageBonuses.is_default({}))
	assert_false(VoyageBonuses.is_default(FULL))


func test_defaults_are_a_fresh_copy() -> void:
	var d: Dictionary = VoyageBonuses.defaults()
	(d["buyable_classes"] as Array).append("galleon")
	assert_eq(VoyageBonuses.defaults()["buyable_classes"], ["sloop"])


func test_full_bonuses_are_valid() -> void:
	assert_eq(VoyageBonuses.error(FULL), "")


func test_malformed_bonuses_are_rejected() -> void:
	var missing: Dictionary = VoyageBonuses.defaults()
	missing.erase("claim_percent")
	var extra: Dictionary = _with("speed_bonus", 1)
	var bad: Array[Dictionary] = [
		missing, extra,
		_with("vision_bonus", 3), _with("vision_bonus", -1), _with("vision_bonus", "1"),
		_with("vision_bonus", 1.5),
		_with("trade_fee_percent", 110), _with("trade_fee_percent", 175),
		_with("clean_ticks", 30), _with("clean_ticks", 0), _with("clean_ticks", 80),
		_with("start_map_pieces", 2),
		_with("reload_percent", 0), _with("reload_percent", 101),
		_with("salvage_percent", 0), _with("claim_percent", 120),
		_with("buyable_classes", []), _with("buyable_classes", ["brigantine"]),
		_with("buyable_classes", ["sloop", "sloop"]), _with("buyable_classes", ["sloop", "raft"]),
		_with("buyable_classes", ["sloop", 1]), _with("buyable_classes", "sloop"),
	]
	for d: Dictionary in bad:
		assert_ne(VoyageBonuses.error(d), "", str(d))
		assert_null(VoyageBonuses.normalised(d), str(d))


func test_normalised_turns_json_floats_into_ints_and_orders_classes() -> void:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(FULL))
	parsed["buyable_classes"] = ["galleon", "sloop", "brigantine"]
	var n: Dictionary = VoyageBonuses.normalised(parsed)
	assert_eq(n, FULL)
	assert_true(n["vision_bonus"] is int)
	assert_eq(StateHash.of(n), StateHash.of(FULL))


func test_normalised_empty_means_defaults() -> void:
	assert_eq(VoyageBonuses.normalised({}), VoyageBonuses.defaults())


func test_scale_rounds_down_and_keeps_at_least_one_tick() -> void:
	assert_eq(VoyageBonuses.scale(60, 100), 60)
	assert_eq(VoyageBonuses.scale(60, 55), 33)
	assert_eq(VoyageBonuses.scale(40, 70), 28)
	assert_eq(VoyageBonuses.scale(50, 90), 45)
	assert_eq(VoyageBonuses.scale(1, 55), 1)
	assert_eq(VoyageBonuses.scale(3, 1), 1)


# --- voyage setup and serialisation ---

func _voyage(bonuses: Dictionary = {}) -> Voyage:
	return Voyage.create(ValidMapBuilder.build(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, null, bonuses)


func test_voyage_records_its_bonuses_in_the_state() -> void:
	assert_eq(_voyage(FULL).get_state().bonuses, FULL)
	assert_eq(_voyage().get_state().bonuses, VoyageBonuses.defaults())


func test_malformed_bonuses_refuse_the_voyage() -> void:
	assert_null(_voyage(_with("vision_bonus", 9)))
	assert_null(Voyage.create_from_seed(14, 5, 3, 60.0,
		[0, 0, 0] as Array[int], _with("reload_percent", 0)))


func test_state_with_bonuses_round_trips_through_a_dict_and_json() -> void:
	var s: VoyageState = _voyage(FULL).get_state()
	var d: Dictionary = s.to_dict()
	assert_eq(d["bonuses"], FULL)
	var back: VoyageState = VoyageState.from_dict(d)
	assert_not_null(back)
	assert_eq(back.bonuses, FULL)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))
	var parsed: VoyageState = VoyageState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(parsed)
	assert_eq(parsed.bonuses, FULL)


func test_default_bonuses_write_no_key_so_old_states_hash_alike() -> void:
	var none: Dictionary = _voyage().get_state().to_dict()
	var explicit: Dictionary = _voyage(VoyageBonuses.defaults()).get_state().to_dict()
	assert_false(none.has("bonuses"))
	assert_false(explicit.has("bonuses"))
	assert_eq(StateHash.of(explicit), StateHash.of(none))
	var back: VoyageState = VoyageState.from_dict(none)
	assert_not_null(back, "a state without a bonuses key loads")
	assert_true(VoyageBonuses.is_default(back.bonuses))


func test_state_from_dict_rejects_malformed_bonuses() -> void:
	var d: Dictionary = _voyage(FULL).get_state().to_dict()
	for bad: Variant in [null, 3, "x", {}, _with("clean_ticks", 7), _with("vision_bonus", 5)]:
		var copy: Dictionary = d.duplicate(true)
		copy["bonuses"] = bad
		assert_null(VoyageState.from_dict(copy), str(bad))


func _record(bonuses: Dictionary) -> Replay:
	return Replay.record(ValidMapBuilder.build().to_dict(), ScriptedVoyage.SIM_SEED,
		ScriptedVoyage.DURATION_SECONDS, ScriptedVoyage.SHIP_CLASSES, ScriptedVoyage.commands(),
		bonuses)


## Records once per bonus set for the replay and determinism tests below.
var _default_replay: Replay = null
var _full_replay: Replay = null


func before_all() -> void:
	_default_replay = _record({})
	_full_replay = _record(FULL)


func test_replay_carries_its_bonuses_through_json() -> void:
	assert_not_null(_full_replay)
	var d: Dictionary = _full_replay.to_dict()
	assert_eq(d["bonuses"], FULL)
	var loaded: Replay = Replay.from_dict(JSON.parse_string(JSON.stringify(d, "\t", true, true)))
	assert_not_null(loaded)
	assert_eq(loaded.bonuses, FULL)
	assert_true(loaded.run())
	assert_eq(loaded.verify(), "")
	assert_eq(loaded.final_hash, _full_replay.expected_hash)


func test_replay_without_bonuses_writes_no_key() -> void:
	assert_false(_default_replay.to_dict().has("bonuses"))
	assert_false(_record(VoyageBonuses.defaults()).to_dict().has("bonuses"))


func test_replay_from_dict_rejects_malformed_bonuses() -> void:
	var d: Dictionary = _full_replay.to_dict()
	for bad: Variant in [null, [], {}, _with("trade_fee_percent", 101)]:
		var copy: Dictionary = d.duplicate(true)
		copy["bonuses"] = bad
		assert_null(Replay.from_dict(copy), str(bad))


func test_same_seed_commands_and_bonuses_give_the_same_hash() -> void:
	var again: Replay = _record(FULL)
	assert_eq(again.final_hash, _full_replay.final_hash)
	assert_false(StateHash.has_unsupported(_voyage(FULL).get_state().to_dict()))


## Final state of a replay's voyage, hashed without the recorded bonuses key, so
## only gameplay differences count.
func _gameplay_hash(r: Replay) -> String:
	var v: Voyage = r.create_voyage()
	for cmd: Command in r.commands:
		assert_true(v.submit(cmd))
	v.run_until_end()
	var d: Dictionary = v.get_state().to_dict()
	d.erase("bonuses")
	return StateHash.of(d)


func test_bonuses_change_the_final_hash() -> void:
	assert_ne(_full_replay.final_hash, _default_replay.final_hash)
	# Not just the recorded key: the voyage itself plays out differently.
	assert_ne(_gameplay_hash(_full_replay), _gameplay_hash(_default_replay))
	assert_eq(_gameplay_hash(_default_replay), _default_replay.final_hash)


func test_default_bonuses_give_the_same_hash_as_no_bonuses() -> void:
	assert_eq(_record(VoyageBonuses.defaults()).final_hash, _default_replay.final_hash)
