extends GutTest
## SitePlacer is exercised through generated terrain: build it the way
## MapGenerator does, then place sites and check the results.


func _terrain(seed: int, captains: int) -> Array:
	var rng := SeededRandom.new(seed)
	var size: Vector2i = SeaMap.size_for(captains)
	var m: SeaMap = SeaMap.create(size.x, size.y)
	m.seed = seed
	m.captain_count = captains
	var blocked: PackedByteArray = HomePlacer.place(m, rng)
	IslandPlacer.place(m, rng, blocked)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	return [m, rng, fields]


func test_places_every_kind_of_site_and_balances_loot() -> void:
	var placed: int = 0
	for s: int in range(1, 21):
		var t: Array = _terrain(s, 4)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue  # the generator retries these
		placed += 1
		assert_between(m.wrecks.size(), MapRules.WRECKS_MIN, MapRules.WRECKS_MAX)
		assert_between(m.crate_points.size(), MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX)
		assert_false(m.treasure_spots.is_empty())
		var means: Array[float] = MapFairness.loot_means(m, MapFairness.loot_sites(m))
		assert_lte(LootBalancer.ratio_of(means), MapRules.FAIRNESS_MAX_RATIO, "seed %d" % s)
	assert_gt(placed, 10, "most terrains accept sites on the first try")


func test_all_site_tiles_are_distinct() -> void:
	for s: int in range(1, 11):
		var t: Array = _terrain(s, 3)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		var seen: Dictionary = {}
		var cells: Array[Vector2i] = []
		cells.append_array(m.home_docks)
		cells.append_array(m.crate_points)
		for w: WreckSite in m.wrecks:
			cells.append(w.tile)
		for sp: TreasureSite in m.treasure_spots:
			cells.append(sp.access)
		for isl: IslandSite in m.islands:
			if isl.harbour:
				cells.append(isl.dock)
		for c: Vector2i in cells:
			assert_false(seen.has(c), "seed %d: %s used twice" % [s, c])
			seen[c] = true


func test_fails_when_there_is_too_little_open_sea() -> void:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	for y: int in 30:
		for x: int in 48:
			if x > 12 and x < 40:
				m.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	assert_false(SitePlacer.place(m, SeededRandom.new(1), fields))


func test_placement_is_deterministic() -> void:
	var t1: Array = _terrain(5, 4)
	var t2: Array = _terrain(5, 4)
	var ok1: bool = SitePlacer.place(t1[0], t1[1], t1[2])
	var ok2: bool = SitePlacer.place(t2[0], t2[1], t2[2])
	assert_eq(ok1, ok2)
	assert_eq(StateHash.of(t1[0].to_dict()), StateHash.of(t2[0].to_dict()))


func test_loot_layout_rejects_duplicates_and_loot_beside_harbour_docks() -> void:
	var ok: Array[Vector2i] = [Vector2i(0, 0), Vector2i(5, 5), Vector2i(9, 9)]
	assert_true(SitePlacer.loot_layout_ok(ok, 2))
	var dup: Array[Vector2i] = [Vector2i(5, 5), Vector2i(5, 5), Vector2i(9, 9)]
	assert_false(SitePlacer.loot_layout_ok(dup, 2))
	var beside: Array[Vector2i] = [Vector2i(0, 0), Vector2i(5, 5), Vector2i(6, 6)]
	assert_false(SitePlacer.loot_layout_ok(beside, 2), "diagonal neighbour of the harbour dock")
	var two_away: Array[Vector2i] = [Vector2i(0, 0), Vector2i(5, 5), Vector2i(7, 5)]
	assert_true(SitePlacer.loot_layout_ok(two_away, 2))
	var two_docks: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5)]
	assert_true(SitePlacer.loot_layout_ok(two_docks, 0), "no loot before the docks: only distinctness")


## Seeds whose terrain accepts the skewed start below and must be balanced
## by the climb (deterministic, so pinned; re-pin if generation changes).
const SKEW_SEEDS: Array[int] = [2, 3, 4, 6, 7, 8, 9, 11]


func _skewed_placer(s: int) -> SitePlacer:
	var t: Array = _terrain(s, 4)
	var p := SitePlacer.new()
	p._map = t[0]
	p._rng = t[1]
	p._balancer = LootBalancer.new(t[2])
	p._collect_open_sea()
	p._collect_harbour_options()
	p._wreck_count = 8
	p._treasure_count = 3
	p._collect_treasure_options()
	var started: bool = false
	for _try: int in SitePlacer.LAYOUT_TRIES:
		started = p._start_layout(6)
		if started:
			break
	if not started:
		return null
	# Pile every wreck next to dock 0.
	var near: Array[Vector2i] = p._open.duplicate()
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return p._balancer.distance(0, a) < p._balancer.distance(0, b))
	for i: int in 8:
		p._loot[i] = near[i * 3]
	return p if p._layout_ok() else null


func test_climb_balances_a_deliberately_skewed_start() -> void:
	for s: int in SKEW_SEEDS:
		var p: SitePlacer = _skewed_placer(s)
		assert_not_null(p, "seed %d: skewed start is usable" % s)
		if p == null:
			continue
		var before: float = LootBalancer.ratio_of(p._balancer.means(p._loot))
		assert_gt(before, MapRules.FAIRNESS_MAX_RATIO, "seed %d skewed start" % s)
		assert_true(p._balance(), "seed %d balanced" % s)
		assert_lte(LootBalancer.ratio_of(p._balancer.means(p._loot)), MapRules.FAIRNESS_MAX_RATIO)
		assert_true(p._layout_ok())


func test_revert_restores_every_proposed_move_exactly() -> void:
	var counts: Dictionary = {SitePlacer.Move.WRECK: 0, SitePlacer.Move.TREASURE: 0, SitePlacer.Move.HARBOUR: 0}
	var no_moves: int = 0
	for s: int in range(1, 11):
		var p: SitePlacer = _skewed_placer(s)
		if p == null:
			continue
		var rng := SeededRandom.new(s)
		for _i: int in 300:
			var loot: Array[Vector2i] = p._loot.duplicate()
			var treasure: Array[int] = p._treasure_pick.duplicate()
			var harbour: Array[int] = p._harbour_pick.duplicate()
			var moved: bool = p._propose(rng.randi_range(0, 3))
			if moved:
				counts[p._undo_move] += 1
				p._revert()
			else:
				no_moves += 1
			assert_eq(p._loot, loot, "seed %d loot" % s)
			assert_eq(p._treasure_pick, treasure, "seed %d treasure picks" % s)
			assert_eq(p._harbour_pick, harbour, "seed %d harbour picks" % s)
	for kind: int in counts:
		assert_gt(counts[kind], 0, "move kind %d occurred" % kind)
	assert_gt(no_moves, 0, "collisions are reported as no move")
