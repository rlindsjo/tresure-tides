extends GutTest
## LootLayer updates by diffing: nodes persist across ticks, come and go with items.

var _v: Voyage
var _runner: VoyageRunner
var _layer: LootLayer


func before_each() -> void:
	_v = SimHelpers.voyage(SimHelpers.empty_sea(30, 3),
		[Vector2i(1, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = _v.get_state()
	state.crates.clear()
	state.wrecks.clear()
	state.treasure.clear()
	state.claims.clear()
	var c := Crate.new()
	c.id = 1
	c.tile = Vector2i(3, 1)
	state.crates.append(c)
	state.captain_for_slot(0).fog[1 * 30 + 3] = 1
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(_v)
	_layer = LootLayer.new()
	add_child_autofree(_layer)
	_layer.bind(_runner, VoyageArt.new())


func test_existing_nodes_are_kept_between_ticks() -> void:
	var before: Node = _layer.nodes["crate:1"]
	_runner.step_once()
	_runner.step_once()
	assert_same(_layer.nodes["crate:1"], before)


func test_crate_node_leaves_when_collected() -> void:
	var node: Node = _layer.nodes["crate:1"]
	_v.get_state().crates[0].respawn_at = 999
	_runner.step_once()
	assert_true(node.is_queued_for_deletion())
	assert_false(_layer.nodes.has("crate:1"))


func test_known_treasure_node_is_above_the_fog() -> void:
	var state: VoyageState = _v.get_state()
	var t := TreasureSpot.new()
	t.id = 5
	t.tile = Vector2i(25, 1)
	state.treasure.append(t)
	state.captain_for_slot(0).known_treasure.append(5)
	_runner.step_once()
	var x: Node2D = _layer.nodes["treasure:5"]
	assert_false(x.z_as_relative)
	assert_gt(x.z_index, ViewConstants.Z_FOG)


func test_claim_node_is_replaced_when_the_owner_changes() -> void:
	var state: VoyageState = _v.get_state()
	state.map.islands.append(SimHelpers.harbour(7, Vector2i(5, 2), Vector2i(5, 1)))
	var claim := IslandClaim.new()
	claim.island_id = 7
	state.claims.append(claim)
	state.captain_for_slot(0).fog[1 * 30 + 5] = 1
	_runner.step_once()
	var neutral: Node = _layer.nodes["claim:7"]
	claim.owner = state.captain_for_slot(0).id
	_runner.step_once()
	assert_ne(_layer.nodes["claim:7"], neutral)


func test_fish_bob_stays_within_its_range_and_moves() -> void:
	var lo: float = 0.0
	var hi: float = 0.0
	for i in 100:
		var b: float = LootLayer.fish_bob(float(i) * 0.1, 0.0)
		lo = minf(lo, b)
		hi = maxf(hi, b)
	assert_lte(hi, LootLayer.FISH_BOB_TILES)
	assert_gte(lo, -LootLayer.FISH_BOB_TILES)
	assert_gt(hi - lo, LootLayer.FISH_BOB_TILES)


func test_fish_drift_and_wiggle_stay_in_range_and_move() -> void:
	var drift_hi: float = 0.0
	var wiggle_hi: float = 0.0
	for i in 200:
		var t: float = float(i) * 0.1
		drift_hi = maxf(drift_hi, absf(LootLayer.fish_drift(t, 1.0)))
		wiggle_hi = maxf(wiggle_hi, absf(LootLayer.fish_wiggle(t, 1.0)))
	assert_lte(drift_hi, LootLayer.FISH_DRIFT_TILES)
	assert_gt(drift_hi, LootLayer.FISH_DRIFT_TILES * 0.5)
	assert_lte(wiggle_hi, LootLayer.FISH_WIGGLE_RAD)
	assert_gt(wiggle_hi, LootLayer.FISH_WIGGLE_RAD * 0.5)
	assert_eq(LootLayer.fish_wiggle(2.5, 0.4), LootLayer.fish_wiggle(2.5, 0.4))


func test_dock_has_one_to_three_crates() -> void:
	for x in 10:
		for y in 10:
			var n: int = LootLayer.dock_crate_count(Vector2i(x, y))
			assert_between(n, 1, 3)


func test_home_dock_is_two_pier_pieces_its_crates_and_a_flag() -> void:
	var cell := Vector2i(4, 4)
	var node: Node2D = _layer._home_dock_node(0, cell)
	assert_eq(node.get_child_count(), 2 + LootLayer.dock_crate_count(cell) + 1)
	node.free()


func test_pier_points_from_dock_towards_adjacent_land() -> void:
	var map: SeaMap = SeaMap.create(10, 10)
	var dock := Vector2i(5, 5)
	assert_eq(LootLayer.pier_direction(map, dock), Vector2i(0, -1), "no land: north")
	map.set_kind(Vector2i(6, 5), TileKind.Kind.SAND)
	assert_eq(LootLayer.pier_direction(map, dock), Vector2i(1, 0))
	map.set_kind(Vector2i(5, 4), TileKind.Kind.SAND)
	assert_eq(LootLayer.pier_direction(map, dock), Vector2i(0, -1), "north wins ties")
