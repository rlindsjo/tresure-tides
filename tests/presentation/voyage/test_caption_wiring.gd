extends GutTest
## Which player actions of a real voyage scene put a caption on which ship.


var _scene: VoyageScene
var _layer: CaptionLayer
var _second: Ship


func before_each() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 30),
		[Vector2i(20, 15)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	SimHelpers.put(v, v.get_state().captain_for_slot(0).id, Vector2i(20, 15))
	_scene = VoyageScene.new()
	add_child_autofree(_scene)
	_scene.setup(v)
	_scene.runner.paused = true
	_layer = _scene.view.get_node("Captions")
	_second = SimHelpers.add_ship(v, _scene.runner.player_captain_id, Vector2i(24, 15))


func _tap(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = pressed
		e.position = pos
		_scene.view.input.handle_event(e, 0 if pressed else 100)


func test_starting_a_voyage_shows_no_caption() -> void:
	assert_eq(_layer.planner.ship_ids(), [] as Array[int])


func test_picking_a_ship_says_ahoy_on_that_ship() -> void:
	_tap(_scene.view.camera.world_to_screen(_scene.runner.smoothed_position(_second.id)))
	assert_eq(_layer.planner.ship_ids(), [_second.id] as Array[int])
	assert_eq(_layer.planner.text_for(_second.id), CaptionPlanner.AHOY)


func test_an_accepted_order_says_aye_aye_on_the_selected_ship() -> void:
	var state: VoyageState = _scene.runner.voyage.get_state()
	_scene.runner.selection.select(state, _second.id)
	_tap(_scene.view.camera.world_to_screen(_second.position + Vector2(0, 5)))
	assert_false(state.pending.is_empty(), "the order was accepted")
	assert_eq(_layer.planner.ship_ids(), [_second.id] as Array[int])
	assert_eq(_layer.planner.text_for(_second.id), CaptionPlanner.AYE_AYE)


func test_a_caption_of_a_ship_that_no_longer_exists_is_dropped() -> void:
	_layer.planner.say(999_999, CaptionPlanner.AHOY)
	_layer._process(0.0)
	assert_eq(_layer.planner.ship_ids(), [] as Array[int])


func test_a_cancelled_work_order_of_the_players_ship_shows_a_caption() -> void:
	var cancelled := GameEvent.make(WorkOrders.EVENT_WORK_CANCELLED, 1, {"captain_id": _scene.runner.player_captain_id,
		"ship_id": _second.id, "site_kind": "wreck", "site_id": 1, "reason": "no_space"})
	_scene.runner.ticked.emit([cancelled] as Array[GameEvent])
	assert_eq(_layer.planner.text_for(_second.id), CaptionPlanner.HOLD_FULL)
