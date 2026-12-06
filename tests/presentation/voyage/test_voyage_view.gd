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
