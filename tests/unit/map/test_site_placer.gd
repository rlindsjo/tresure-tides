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
		assert_between(m.crate_points.size(), MapRules.FISH_POINTS_MIN, MapRules.FISH_POINTS_MAX)
		assert_between(m.beach_crates.size(), MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX)
		assert_false(m.treasure_spots.is_empty())
		var means: Array[float] = MapFairness.loot_means(m, MapFairness.loot_sites(m))
		assert_lte(LootBalancer.ratio_of(means), MapRules.FAIRNESS_MAX_RATIO, "seed %d" % s)
	assert_gt(placed, 10, "most terrains accept sites on the first try")


func test_all_site_cells_are_distinct() -> void:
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
			cells.append(w.landing)
		for b: BeachCrateSite in m.beach_crates:
			cells.append(b.landing)
		for sp: TreasureSite in m.treasure_spots:
			cells.append(sp.access)
		for isl: IslandSite in m.islands:
			if isl.harbour:
				cells.append(isl.dock)
		for c: Vector2i in cells:
			assert_false(seen.has(c), "seed %d: %s used twice" % [s, c])
			seen[c] = true


func test_wrecks_lie_on_sand_beside_their_landing() -> void:
	for s: int in range(1, 11):
		var t: Array = _terrain(s, 3)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		for w: WreckSite in m.wrecks:
			assert_eq(m.get_kind(w.tile), TileKind.Kind.SAND)
			assert_true(m.is_sailable(w.landing))
			assert_eq(absi(w.tile.x - w.landing.x) + absi(w.tile.y - w.landing.y), 1)


func test_fish_points_stay_off_every_landing() -> void:
	for s: int in range(1, 11):
		var t: Array = _terrain(s, 4)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		var landings: Dictionary = {}
		for c: Vector2i in MapFairness.loot_sites(m):
			landings[c] = true
		for b: BeachCrateSite in m.beach_crates:
			landings[b.landing] = true
		for c: Vector2i in m.crate_points:
			assert_false(landings.has(c), "seed %d: fish on a landing %s" % [s, c])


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


## A sea map with one island row: sand (1,1), grass (2..4,1)... see callers.
func _strip(rows: Array[String], island: Array[Vector2i]) -> Array:
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	isl.tiles = island
	m.islands.append(isl)
	var open: Dictionary = {}
	for y: int in m.height:
		for x: int in m.width:
			if m.is_sailable(Vector2i(x, y)):
				open[Vector2i(x, y)] = true
	var scan: BeachScan = BeachScan.scan(m, open)
	return [m, scan, TreasureOptions.build(m, scan, LandPath.land_tiles(m))]


func test_treasure_landing_beach_is_the_nearest_free_one() -> void:
	var cells: Array[Vector2i] = []
	for x: int in range(1, 7):
		cells.append(Vector2i(x, 1))
	var s: Array = _strip(["........", ".#gggg#.", "........"] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(4, 1))
	var beaches: Array = options.beaches[at]
	var none: Array[Vector2i] = []
	var k: int = TreasureOptions.nearest_free(beaches, scan, {}, none)
	assert_eq(scan.tiles[beaches[k]], Vector2i(6, 1), "2 steps beats 3")
	assert_eq(options.steps[at][k], 2)
	var taken: Dictionary = {scan.landings[beaches[k]]: true}
	k = TreasureOptions.nearest_free(beaches, scan, taken, none)
	assert_eq(scan.tiles[beaches[k]], Vector2i(1, 1), "the next free beach when the nearest is taken")
	var docks: Array[Vector2i] = [scan.landings[beaches[0]] + Vector2i(1, 0)]
	k = TreasureOptions.nearest_free(beaches, scan, {}, docks)
	assert_eq(scan.tiles[beaches[k]], Vector2i(1, 1), "a landing beside a dock is skipped")
	taken[scan.landings[beaches[1]]] = true
	assert_eq(TreasureOptions.nearest_free(beaches, scan, taken, none), -1)


func test_treasure_beach_ties_go_to_lowest_y_then_x() -> void:
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var s: Array = _strip([".....", ".#g#.", "....."] as Array[String], cells)
	var scan: BeachScan = s[1]
	var options: TreasureOptions = s[2]
	var at: int = options.tiles.find(Vector2i(2, 1))
	assert_eq(options.steps[at], [1, 1])
	assert_eq(scan.tiles[options.beaches[at][0]], Vector2i(1, 1))


func test_treasure_options_skip_tiles_beyond_the_max_walk() -> void:
	var cells: Array[Vector2i] = []
	var row: String = "#"
	for x: int in range(1, 12):
		cells.append(Vector2i(x, 1))
		row += "g"
	cells.append(Vector2i(0, 1))
	var far: String = ".".repeat(row.length())
	var s: Array = _strip([far, row, far] as Array[String], cells)
	var options: TreasureOptions = s[2]
	assert_true(options.tiles.has(Vector2i(MapRules.TREASURE_MAX_WALK, 1)))
	assert_false(options.tiles.has(Vector2i(MapRules.TREASURE_MAX_WALK + 1, 1)))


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
	p._collect_land_options()
	var started: bool = false
	for _try: int in SitePlacer.LAYOUT_TRIES:
		started = p._start_layout(6)
		if started:
			break
	if not started:
		return null
	# Pile every wreck onto the beaches nearest dock 0.
	var near: Array[int] = []
	for b: int in p._scan.tiles.size():
		near.append(b)
	near.sort_custom(func(a: int, b: int) -> bool:
		return p._balancer.distance(0, p._scan.landings[a]) < p._balancer.distance(0, p._scan.landings[b]))
	var next: int = 0
	for i: int in 8:
		while next < near.size():  # the next beach that keeps the layout valid
			p._wreck_beach[i] = near[next]
			p._loot[i] = p._scan.landings[near[next]]
			next += 1
			if p._layout_ok():
				break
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
			var treasure_beach: Array[int] = p._treasure_beach.duplicate()
			var wreck_beach: Array[int] = p._wreck_beach.duplicate()
			var harbour: Array[int] = p._harbour_pick.duplicate()
			var moved: bool = p._propose(rng.randi_range(0, 3))
			if moved:
				counts[p._undo_move] += 1
				p._revert()
			else:
				no_moves += 1
			assert_eq(p._loot, loot, "seed %d loot" % s)
			assert_eq(p._treasure_pick, treasure, "seed %d treasure picks" % s)
			assert_eq(p._treasure_beach, treasure_beach, "seed %d treasure beaches" % s)
			assert_eq(p._wreck_beach, wreck_beach, "seed %d wreck beaches" % s)
			assert_eq(p._harbour_pick, harbour, "seed %d harbour picks" % s)
	for kind: int in counts:
		assert_gt(counts[kind], 0, "move kind %d occurred" % kind)
	assert_gt(no_moves, 0, "collisions are reported as no move")
