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
	IslandPlacer.remove_without_stop(m, DistanceField.from(m, m.home_docks[0]))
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


func test_wrecks_lie_on_sand_with_an_open_stop_cell_and_a_short_boat_trip() -> void:
	for s: int in range(1, 11):
		var t: Array = _terrain(s, 3)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		for w: WreckSite in m.wrecks:
			assert_eq(m.get_kind(w.tile), TileKind.Kind.SAND)
			assert_true(Passability.is_open(m, w.landing))
			assert_between(w.boat_tiles, 1, MapRules.MAX_BOAT_TILES)
			assert_eq(w.boat_tiles, BoatPath.tiles(m, w.landing, w.tile))


func test_treasure_and_wood_carry_boat_and_walk_tiles_from_their_beach() -> void:
	for s: int in range(1, 9):
		var t: Array = _terrain(s, 4)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		for sp: TreasureSite in m.treasure_spots:
			assert_eq(sp.boat_tiles, BoatPath.tiles(m, sp.access, sp.beach))
			assert_between(sp.walk_tiles, 0, MapRules.TREASURE_MAX_WALK)
		for b: BeachCrateSite in m.beach_crates:
			assert_eq(b.boat_tiles, BoatPath.tiles(m, b.landing, b.beach))
			assert_eq(b.walk_tiles, LandPath.walk_tiles(m, b.beach, b.tile))
			assert_between(b.walk_tiles, 0, MapRules.CRATE_MAX_WALK)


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


func test_repick_gives_each_treasure_its_nearest_free_beach_when_still_fair() -> void:
	var checked: int = 0
	for s: int in SKEW_SEEDS:
		var p: SitePlacer = _skewed_placer(s)
		if p == null or not p._balance():
			continue
		for j: int in p._treasure_count:  # put every spot on its farthest beach
			var options: Array = p._treasure.beaches[p._treasure_pick[j]]
			p._treasure_beach[j] = options[options.size() - 1]
			p._loot[p._wreck_count + j] = p._scan.stops[p._treasure_beach[j]][0]
		if not p._layout_ok():
			continue
		var kept: bool = p._repick_treasure_beaches()
		if not kept:
			continue
		checked += 1
		for j: int in p._treasure_count:
			var pick: TreasureOptions.Pick = p._free_beach(j, p._treasure_pick[j])
			assert_eq(p._treasure_beach[j], pick.beach, "seed %d spot %d" % [s, j])
			assert_eq(p._loot[p._wreck_count + j], pick.cell)
		assert_true(p._layout_ok())
	assert_gt(checked, 0, "at least one seed keeps a re-picked layout")


func test_repick_keeps_the_old_beaches_when_the_loot_is_unfair() -> void:
	var tested: int = 0
	for s: int in SKEW_SEEDS:
		var p: SitePlacer = _skewed_placer(s)  # skewed: ratio above the limit
		if p == null:
			continue
		var beach: Array[int] = p._treasure_beach.duplicate()
		var loot: Array[Vector2i] = p._loot.duplicate()
		assert_false(p._repick_treasure_beaches())
		assert_eq(p._treasure_beach, beach)
		assert_eq(p._loot, loot)
		tested += 1
	assert_gt(tested, 0)


func test_repick_is_deterministic() -> void:
	var a: SitePlacer = _skewed_placer(2)
	var b: SitePlacer = _skewed_placer(2)
	assert_not_null(a)
	assert_true(a._balance())
	assert_true(b._balance())
	assert_eq(a._repick_treasure_beaches(), b._repick_treasure_beaches())
	assert_eq(a._treasure_beach, b._treasure_beach)
	assert_eq(a._loot, b._loot)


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
			var beach: int = near[next]
			next += 1
			var cell: Vector2i = p._wreck_cell(i, beach)
			if cell == SitePlacer.NO_CELL:
				continue
			var old_beach: int = p._wreck_beach[i]
			var old_cell: Vector2i = p._loot[i]
			p._wreck_beach[i] = beach
			p._loot[i] = cell
			if p._layout_ok():
				break
			p._wreck_beach[i] = old_beach
			p._loot[i] = old_cell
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


func test_harbour_island_without_a_fitting_dock_is_not_a_harbour() -> void:
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	var open_island := IslandSite.new()
	open_island.tiles = [Vector2i(24, 8)] as Array[Vector2i]
	m.set_kind(Vector2i(24, 8), TileKind.Kind.SAND)
	m.islands.append(open_island)
	var sealed := IslandSite.new()
	sealed.id = 1
	sealed.tiles = [Vector2i(24, 20)] as Array[Vector2i]
	m.set_kind(Vector2i(24, 20), TileKind.Kind.SAND)
	m.islands.append(sealed)
	for i: int in range(22, 27):  # rock ring at distance 2: no cell beside the island has an approach cell
		for edge: Vector2i in [Vector2i(i, 18), Vector2i(i, 22), Vector2i(22, i - 2), Vector2i(26, i - 2)]:
			m.set_kind(edge, TileKind.Kind.ROCK)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	var p := SitePlacer.new()
	p._map = m
	p._rng = SeededRandom.new(1)
	p._balancer = LootBalancer.new(fields)
	p._collect_open_sea()
	p._collect_harbour_options()
	assert_eq(p._harbour_eligible, [0] as Array[int])
	assert_false((p._harbour_docks[0] as Array).is_empty())
	assert_true((p._harbour_docks[1] as Array).is_empty(), "the sealed island offers no dock")


func test_a_walled_in_island_gets_a_piered_dock_through_the_gap() -> void:
	# One sand tile inside a rock ring at distance 2 with a single gap at (26,20):
	# no dock beside the island has an approach cell, but a pier out through the
	# gap does.
	var m: SeaMap = SeaMap.create(48, 30)
	m.captain_count = 3
	m.home_docks = [Vector2i(5, 5), Vector2i(42, 5), Vector2i(42, 24)]
	var isl := IslandSite.new()
	isl.tiles = [Vector2i(24, 20)] as Array[Vector2i]
	m.set_kind(Vector2i(24, 20), TileKind.Kind.SAND)
	m.islands.append(isl)
	for i: int in range(22, 27):
		for edge: Vector2i in [Vector2i(i, 18), Vector2i(i, 22), Vector2i(22, i - 4), Vector2i(26, i - 4)]:
			if edge != Vector2i(26, 20):
				m.set_kind(edge, TileKind.Kind.ROCK)
	var fields: Array[DistanceField] = []
	for d: Vector2i in m.home_docks:
		fields.append(DistanceField.from(m, d))
	var p := SitePlacer.new()
	p._map = m
	p._rng = SeededRandom.new(1)
	p._balancer = LootBalancer.new(fields)
	p._collect_open_sea()
	p._collect_harbour_options()
	assert_eq(p._harbour_eligible, [0] as Array[int])
	var options: Array = p._harbour_docks[0]
	assert_false(options.is_empty())
	for fit: DockFit.Fit in options:
		assert_false(fit.pier.is_empty(), "dock %s needs a pier" % [fit.dock])
		assert_true(DockFit.has_approach(m, fit.dock, fit.pier))
		assert_lte(fit.pier.size(), MapRules.DOCK_MAX_SHIFT)


func test_a_harbour_dock_fitted_on_a_pier_is_written_with_its_pier() -> void:
	var placed_with_pier: int = 0
	for s: int in range(1, 41):
		var t: Array = _terrain(s, 4)
		var m: SeaMap = t[0]
		if not SitePlacer.place(m, t[1], t[2]):
			continue
		for isl: IslandSite in m.islands:
			if isl.harbour:
				assert_true(DockFit.has_approach(m, isl.dock, isl.pier), "seed %d island %d" % [s, isl.id])
				if not isl.pier.is_empty():
					placed_with_pier += 1
					assert_false(Passability.is_open(m, isl.pier[0]), "pier cells are closed")
	gut.p("harbour docks on a pier: %d" % placed_with_pier)
