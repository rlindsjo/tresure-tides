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
