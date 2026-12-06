class_name VoyageView
extends Node2D
## Assembles the voyage layers under one node, in a fixed draw order:
## terrain, loot, ships, route, fog, camera (later children draw on top).
##
## Each layer has its own _add_*_layer() method, called in that order from
## setup(). A task adds its layer by filling in only its own method, so
## merges do not touch the same lines:
##   T1 terrain -> _add_terrain_layer
##   T4 loot, fog -> _add_loot_layer, _add_fog_layer
##   T5 ships, route, camera -> _add_ships_layer, _add_route_layer, _add_camera
## Layers are added with _add_layer(), which keeps the order stable.

var runner: VoyageRunner
var art: VoyageArt
var layers: Array[Node] = []
var camera: VoyageCamera
var input: VoyageInput


func setup(new_runner: VoyageRunner, new_art: VoyageArt) -> void:
	runner = new_runner
	art = new_art
	_add_terrain_layer()
	_add_loot_layer()
	_add_ships_layer()
	_add_route_layer()
	_add_fog_layer()
	_add_camera()


## Adds a layer as the next (topmost so far) child.
func _add_layer(layer: Node) -> void:
	layers.append(layer)
	add_child(layer)


func _add_terrain_layer() -> void:
	var terrain := TerrainLayer.new()
	terrain.build(runner.voyage.get_state().map)
	_add_layer(terrain)


func _add_loot_layer() -> void:
	var layer := LootLayer.new()
	_add_layer(layer)
	layer.bind(runner, art as VoyageArt)


func _add_ships_layer() -> void:
	var ships := Node2D.new()
	ships.name = "Ships"
	ships.z_index = ViewConstants.Z_SHIPS
	for ship: Ship in runner.voyage.get_state().ships:
		var ship_view := ShipView.new()
		ships.add_child(ship_view)
		# The player's ship is drawn above the rivals.
		if ship.captain_id == runner.player_captain_id:
			ship_view.z_index = 1
		ship_view.setup(runner, art, ship.captain_id)
	_add_layer(ships)


func _add_route_layer() -> void:
	var route := RouteLine.new()
	route.name = "Route"
	route.z_index = ViewConstants.Z_ROUTE
	route.setup(runner)
	_add_layer(route)


func _add_fog_layer() -> void:
	var layer := FogLayer.new()
	_add_layer(layer)
	layer.bind(runner)


func _add_camera() -> void:
	camera = VoyageCamera.new()
	camera.name = "Camera"
	_add_layer(camera)
	camera.setup(runner)
	camera.make_current()
	input = VoyageInput.new()
	input.name = "Input"
	_add_layer(input)
	input.setup(runner, camera)
