extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 11
const SHIP_CELL: Vector2i = Vector2i(20, 1)
const SHIP_POS: Vector2 = Vector2(20.5, 1.5)
const Kind := AiOption.Kind


## One captain, one ship at SHIP_CELL on a 40x3 sea (own dock (0,1), rival dock (39,1)).
func _setup() -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 3),
			[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	var obs: Observation = Observation.build(s, s.captains[0].id)
	obs.own_ships[0]["cell"] = SHIP_CELL
	obs.own_ships[0]["position"] = SHIP_POS
	obs.own_ships[0]["stopped"] = true
	return {"ai": ai, "obs": obs}


func _merchant(id: int, position: Vector2, cargo: int = 6) -> Dictionary:
	return {"id": id, "position": position, "port_key": "", "untouchable": false,
		"cargo_count": cargo}


func _rival(id: int, position: Vector2, cargo: int) -> Dictionary:
	return {"id": id, "captain_id": 99, "ship_class": SLOOP, "position": position,
		"cargo_count": cargo, "drenched": false}


func _crate(obs: Observation, id: int, cell: Vector2i) -> void:
	obs.crates.append({"id": id, "tile": cell, "landing": cell, "kind": "fish", "present": true})


func _options(d: Dictionary, personality: String) -> Array[AiOption]:
	var ai: AICaptain = d["ai"]
	ai.weights = Personality.by_name(personality)
	var obs: Observation = d["obs"]
	return ai.build_options(obs.own_ships[0], obs, {})


func _top(d: Dictionary, personality: String) -> int:
	var best: AiOption = null
	for o: AiOption in _options(d, personality):
		if AiOption.better(o, best):
			best = o
	return Kind.IDLE if best == null else best.kind


func _has(d: Dictionary, personality: String, kind: int) -> bool:
	for o: AiOption in _options(d, personality):
		if o.kind == kind:
			return true
	return false


func _tops(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for n: String in Personality.NAMES:
		out[n] = _top(d, n)
	return out


## How many other personalities choose differently from `who`.
func _differs(tops: Dictionary, who: String) -> int:
	var n: int = 0
	for other: String in tops:
		if other != who and tops[other] != tops[who]:
			n += 1
	return n


# --- crafted situations ---

func _merchant_far() -> Dictionary:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).merchants.append(_merchant(1, Vector2(15.5, 1.5)))
	return d


func _fog_and_crate() -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_crate(obs, 1, Vector2i(17, 1))
	obs.frontier.clear()
	obs.frontier.append({"cell": Vector2i(26, 1), "new_cells": 8})
	return d


func _dropped_and_crate() -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_crate(obs, 1, Vector2i(17, 1))
	obs.dropped.append({"id": 7, "position": Vector2(23.5, 1.5), "kind": "wood",
		"expires_tick": obs.tick + 2000})
	return d


func _threatened_port_and_crate() -> Dictionary:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	_crate(obs, 1, Vector2i(17, 1))
	obs.ports.append({"key": "island:5", "cell": Vector2i(30, 1), "is_home": false,
		"safety": 70, "recent_raid": true})
	obs.other_ships.append(_rival(50, Vector2(25.5, 1.5), 0))
	return d


# --- data ---

func test_five_personalities_with_every_weight_in_range() -> void:
	assert_eq(Personality.NAMES.size(), 5)
	for n: String in Personality.NAMES:
		var w: Dictionary = Personality.by_name(n)
		assert_false(w.is_empty(), n)
		for name: String in Personality.WEIGHT_NAMES:
			assert_true(w.has(name), n + " has " + name)
			assert_between(float(w[name]), Personality.MIN_WEIGHT, Personality.MAX_WEIGHT, n + name)


func test_by_name_rejects_unknown_names() -> void:
	assert_true(Personality.by_name("pirate king").is_empty())
	assert_false(Personality.is_known("pirate king"))
	assert_true(Personality.is_known("turtle"))


func test_by_name_returns_a_copy() -> void:
	var w: Dictionary = Personality.by_name("bully")
	w["raid_merchant"] = 0.0
	assert_eq(Personality.by_name("bully")["raid_merchant"], 1.8)


func test_roster_has_five_unique_names_and_colours_for_the_five_personalities() -> void:
	var names: Dictionary = {}
	var colours: Dictionary = {}
	var kinds: Dictionary = {}
	for e: Dictionary in CaptainRoster.ENTRIES:
		names[e["name"]] = true
		colours[e["colour"]] = true
		kinds[e["personality"]] = true
		assert_true(Personality.is_known(e["personality"]))
	assert_eq(CaptainRoster.ENTRIES.size(), 5)
	assert_eq(names.size(), 5)
	assert_eq(colours.size(), 5)
	assert_eq(kinds.size(), 5)
	assert_eq(CaptainRoster.for_personality("turtle")["name"], "Cautious Cora")
	assert_true(CaptainRoster.for_personality("nobody").is_empty())


# --- top choices differ ---

func test_merchant_near_trader_and_turtle_leave_it_bully_explorer_opportunist_raid() -> void:
	var tops: Dictionary = _tops(_merchant_far())
	assert_ne(tops["trader"], Kind.RAID_MERCHANT)
	assert_ne(tops["turtle"], Kind.RAID_MERCHANT)
	assert_eq(tops["bully"], Kind.RAID_MERCHANT)
	assert_eq(tops["explorer"], Kind.RAID_MERCHANT)
	assert_eq(tops["opportunist"], Kind.RAID_MERCHANT)
	assert_gte(_differs(tops, "bully"), 2)
	assert_gte(_differs(tops, "trader"), 2)


func test_trader_never_gets_a_raid_option() -> void:
	var d: Dictionary = _merchant_far()
	assert_false(_has(d, "trader", Kind.RAID_MERCHANT))
	assert_true(_has(d, "bully", Kind.RAID_MERCHANT))


func test_explorer_raids_only_far_from_its_ports() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(11.5, 1.5)))  # 11 tiles from own dock
	assert_false(_has(d, "explorer", Kind.RAID_MERCHANT))
	assert_true(_has(d, "bully", Kind.RAID_MERCHANT))
	obs.merchants[0]["position"] = Vector2(13.5, 1.5)  # 13 tiles
	assert_true(_has(d, "explorer", Kind.RAID_MERCHANT))


func test_opportunist_raid_is_worth_more_near_a_rivals_port() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	# 7 tiles from the rival dock, outside its 6-tile no-shooting zone.
	obs.merchants.append(_merchant(1, Vector2(32.5, 1.5)))
	var near: float = _raid_value(d, Personality.by_name("opportunist"))
	var plain: Dictionary = Personality.by_name("opportunist")
	plain.erase("raid_rival_port_bonus")
	assert_almost_eq(near - _raid_value(d, plain),
			6.0 * 1.5 * 0.5, 0.0001)  # 6 cargo * weight 1.5 * (bonus 1.5 - 1)
	obs.merchants[0]["position"] = Vector2(20.5, 1.5)  # far from every rival port
	assert_almost_eq(_raid_value(d, Personality.by_name("opportunist")), _raid_value(d, plain), 0.0001)


func _raid_value(d: Dictionary, weights: Dictionary) -> float:
	var ai: AICaptain = d["ai"]
	ai.weights = weights
	var obs: Observation = d["obs"]
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		if o.kind == Kind.RAID_MERCHANT:
			return o.value
	return -1.0


func test_opportunist_rival_port_also_counts_islands_a_rival_holds() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(25.5, 1.5)))
	var before: float = _raid_value(d, Personality.by_name("opportunist"))
	obs.claims.append({"island_id": 3, "owner": 99, "dock": Vector2i(30, 1), "harbour": false})
	assert_gt(_raid_value(d, Personality.by_name("opportunist")), before)


func test_bully_chases_only_the_richest_rival() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.other_ships.append(_rival(50, Vector2(28.5, 1.5), 1))
	obs.other_ships.append(_rival(51, Vector2(30.5, 1.5), 3))
	var targets: Array[int] = []
	for o: AiOption in _options(d, "bully"):
		if o.kind == Kind.CHASE_RIVAL:
			targets.append(o.target_id)
	assert_eq(targets, [51] as Array[int])
	var others: int = 0
	for o: AiOption in _options(d, "opportunist"):
		if o.kind == Kind.CHASE_RIVAL:
			others += 1
	assert_eq(others, 2)


func test_explorer_goes_for_fog_where_trader_takes_the_crate() -> void:
	var tops: Dictionary = _tops(_fog_and_crate())
	assert_eq(tops["explorer"], Kind.EXPLORE)
	assert_eq(tops["trader"], Kind.CRATE)
	assert_eq(tops["turtle"], Kind.CRATE)
	assert_gte(_differs(tops, "explorer"), 2)


func test_explore_value_is_one_gold_per_ten_new_cells_times_weight() -> void:
	var d: Dictionary = _fog_and_crate()
	for o: AiOption in _options(d, "explorer"):
		if o.kind == Kind.EXPLORE:
			assert_almost_eq(o.value, 8.0 / 10.0 * 1.8, 0.0001)
			return
	fail_test("no EXPLORE option")


func test_default_weights_do_not_explore() -> void:
	var d: Dictionary = _fog_and_crate()
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	for o: AiOption in ai.build_options(obs.own_ships[0], obs, {}):
		assert_ne(o.kind, Kind.EXPLORE)


func test_opportunist_grabs_dropped_cargo_where_others_take_the_crate() -> void:
	var tops: Dictionary = _tops(_dropped_and_crate())
	assert_eq(tops["opportunist"], Kind.GRAB_DROPPED)
	assert_eq(tops["trader"], Kind.CRATE)
	assert_eq(tops["explorer"], Kind.CRATE)
	assert_gte(_differs(tops, "opportunist"), 2)


func test_turtle_guards_a_threatened_port_where_bully_and_explorer_do_not() -> void:
	var tops: Dictionary = _tops(_threatened_port_and_crate())
	assert_eq(tops["turtle"], Kind.GUARD_PORT)
	assert_ne(tops["bully"], Kind.GUARD_PORT)
	assert_ne(tops["explorer"], Kind.GUARD_PORT)
	assert_gte(_differs(tops, "turtle"), 2)


func test_turtle_banks_sooner_and_bully_later_with_the_same_cargo() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.own_ships[0]["cargo"] = ["wood", "wood"]
	# M3-T19: the turtle's bank_min_load (2) is met by two items; the bully
	# waits for OptionScorer.BANK_MIN_LOAD while it has other things to do.
	assert_true(_has(d, "turtle", Kind.BANK))
	assert_false(_has(d, "bully", Kind.BANK))
	# With a load both bank, the turtle's urgency is higher.
	obs.own_ships[0]["cargo"] = ["wood", "wood", "wood"]
	var scores: Dictionary = {}
	for n: String in ["turtle", "bully"]:
		for o: AiOption in _options(d, n):
			if o.kind == Kind.BANK:
				scores[n] = o.score
	assert_gt(scores["turtle"], scores["bully"])


func test_trader_expands_and_claims_more_than_bully() -> void:
	var d: Dictionary = _setup()
	(d["obs"] as Observation).claims.append(
			{"island_id": 4, "owner": -1, "dock": Vector2i(10, 1), "harbour": true})
	var values: Dictionary = {}
	for n: String in ["trader", "bully"]:
		for o: AiOption in _options(d, n):
			if o.kind == Kind.CLAIM_ISLAND:
				values[n] = o.value
	assert_gt(values["trader"], values["bully"])


func test_every_personality_has_a_situation_where_it_stands_alone_from_two_others() -> void:
	var situations: Array[Dictionary] = [_merchant_far(), _fog_and_crate(),
		_dropped_and_crate(), _threatened_port_and_crate()]
	for n: String in Personality.NAMES:
		var found: bool = false
		for s: Dictionary in situations:
			if _differs(_tops(s), n) >= 2:
				found = true
		assert_true(found, n)


func test_same_situation_same_choice_twice() -> void:
	var d: Dictionary = _fog_and_crate()
	for n: String in Personality.NAMES:
		assert_eq(_top(d, n), _top(d, n))


func test_explorer_skips_a_merchant_at_exactly_twelve_tiles() -> void:
	var d: Dictionary = _setup()
	var obs: Observation = d["obs"]
	obs.merchants.append(_merchant(1, Vector2(12.5, 1.5)))  # exactly 12 from the dock centre
	assert_false(_has(d, "explorer", Kind.RAID_MERCHANT))
	obs.merchants[0]["position"] = Vector2(12.6, 1.5)
	assert_true(_has(d, "explorer", Kind.RAID_MERCHANT))


func test_observation_frontier_marks_revealed_cells_next_to_fog() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 3),
			[Vector2i(0, 1), Vector2i(39, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP, SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var captain: Captain = s.captains[0]
	for i: int in captain.fog.size():
		captain.fog[i] = 1 if i % m.width < 8 else 0
	# Stride-4 cells: x=0 has no fog neighbour (the others are off the map), x=4
	# has one (x=8 is fog), x=8 and beyond are not revealed.
	var obs: Observation = Observation.build(s, captain.id)
	assert_eq(obs.frontier.size(), 1)
	assert_eq(obs.frontier[0]["cell"], Vector2i(4, 0))
	assert_eq(obs.frontier[0]["new_cells"], Observation.NEW_CELLS_PER_PROBE)


