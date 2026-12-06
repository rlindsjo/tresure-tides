extends GutTest


func test_the_players_ship_is_drawn_above_every_rival() -> void:
	var docks: Array[Vector2i] = [Vector2i(2, 2), Vector2i(20, 2), Vector2i(2, 8)]
	var classes: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10), docks, classes)
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(v)
	var view := VoyageView.new()
	add_child_autofree(view)
	view.setup(runner, VoyageArt.new())
	var ships: Node = view.get_node("Ships")
	var player_z: int = -1
	var rival_z: Array[int] = []
	for child: Node in ships.get_children():
		var ship_view: ShipView = child
		if ship_view.captain_id == runner.player_captain_id:
			player_z = ship_view.z_index
		else:
			rival_z.append(ship_view.z_index)
	assert_eq(rival_z.size(), 2)
	for z: int in rival_z:
		assert_gt(player_z, z)


func _view_for(v: Voyage) -> Array:
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(v)
	var view := VoyageView.new()
	add_child_autofree(view)
	view.setup(runner, VoyageArt.new())
	return [runner, view]


func test_there_is_one_view_per_ship_keyed_by_ship_id() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10),
		[Vector2i(2, 2), Vector2i(20, 2)] as Array[Vector2i],
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var extra: Ship = SimHelpers.add_ship(v, v.get_state().captain_for_slot(0).id, Vector2i(5, 5))
	var made: Array = _view_for(v)
	var view: VoyageView = made[1]
	assert_eq(view.ship_views.size(), 3)
	assert_true(view.ship_views.has(extra.id))
	assert_eq((view.ship_views[extra.id] as ShipView).ship_id, extra.id)


func test_a_view_is_added_when_a_ship_is_bought() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10),
		[Vector2i(2, 2)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var made: Array = _view_for(v)
	var runner: VoyageRunner = made[0]
	var view: VoyageView = made[1]
	assert_eq(view.ship_views.size(), 1)
	var bought: Ship = SimHelpers.add_ship(v, runner.player_captain_id, Vector2i(5, 5))
	var ev: Array[GameEvent] = [GameEvent.make(ShipPurchase.EVENT_SHIP_BOUGHT, 1,
		{"captain_id": runner.player_captain_id, "ship_id": bought.id, "cell": [5, 5]})]
	runner.ticked.emit(ev)
	assert_eq(view.ship_views.size(), 2)
	assert_eq((view.ship_views[bought.id] as ShipView).position, bought.position * 64.0)
	runner.ticked.emit(ev)
	assert_eq(view.ship_views.size(), 2, "the same event twice adds no second view")


func test_the_selected_ship_has_a_ring() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10),
		[Vector2i(2, 2)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var second: Ship = SimHelpers.add_ship(v, v.get_state().captain_for_slot(0).id, Vector2i(5, 5))
	var made: Array = _view_for(v)
	var runner: VoyageRunner = made[0]
	var view: VoyageView = made[1]
	var first_id: int = runner.selection.selected_id
	assert_true((view.ship_views[first_id] as ShipView).is_selected())
	assert_false((view.ship_views[second.id] as ShipView).is_selected())
	runner.selection.select(v.get_state(), second.id)
	assert_true((view.ship_views[second.id] as ShipView).is_selected())
	assert_false((view.ship_views[first_id] as ShipView).is_selected())
