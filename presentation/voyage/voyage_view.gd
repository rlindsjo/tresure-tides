class_name VoyageView
extends Node2D
## Assembles the voyage layers under one node, in a fixed draw order:
## terrain, loot, ships, route, fog, camera, captions (later children draw on top).
##
## Each layer has its own _add_*_layer() method, called in that order from
## setup(). A task adds its layer by filling in only its own method, so
## merges do not touch the same lines:
##   T1 terrain -> _add_terrain_layer
##   T4 loot, fog -> _add_loot_layer, _add_fog_layer
##   T5 ships, destination markers, camera -> _add_ships_layer, _add_marker_layer, _add_camera
## Layers are added with _add_layer(), which keeps the order stable.

var runner: VoyageRunner
var art: VoyageArt
var layers: Array[Node] = []
var camera: VoyageCamera
var input: VoyageInput
## Harbour cosmetics of the player's ships ({"flag", "sail"}); set before setup().
var player_look: Dictionary = {}
var _ships_node: Node2D
## ship_id -> ShipView
var ship_views: Dictionary = {}


func setup(new_runner: VoyageRunner, new_art: VoyageArt) -> void:
	runner = new_runner
	art = new_art
	_add_terrain_layer()
	_add_ambience_layer()
	_add_harbour_prop_layer()
	_add_loot_layer()
	_add_ships_layer()
	_add_marker_layer()
	_add_merchant_layer()
	_add_battle_layer()
	_add_event_layer()
	_add_fog_layer()
	_add_camera()
	_add_caption_layer()


## Adds a layer as the next (topmost so far) child.
func _add_layer(layer: Node) -> void:
	layers.append(layer)
	add_child(layer)


func _add_terrain_layer() -> void:
	var terrain := TerrainLayer.new()
	terrain.build(runner.voyage.get_state().map)
	_add_layer(terrain)


func _add_ambience_layer() -> void:
	if not ViewConstants.AMBIENCE_ENABLED:
		return
	var layer := AmbienceLayer.new()
	layer.build(runner.voyage.get_state().map)
	layer.bind(runner)
	_add_layer(layer)


func _add_harbour_prop_layer() -> void:
	var layer := HarbourPropLayer.new()
	layer.name = "HarbourProps"
	_add_layer(layer)
	layer.bind(runner.voyage.get_state())


func _add_loot_layer() -> void:
	var layer := LootLayer.new()
	_add_layer(layer)
	layer.bind(runner, art as VoyageArt)


func _add_ships_layer() -> void:
	_ships_node = Node2D.new()
	_ships_node.name = "Ships"
	_ships_node.z_index = ViewConstants.Z_SHIPS
	for ship: Ship in runner.voyage.get_state().ships:
		_add_ship_view(ship)
	_add_layer(_ships_node)
	runner.ticked.connect(_on_ticked)


## One view per ship; later ships (bought ones) are added as their event arrives.
func _add_ship_view(ship: Ship) -> void:
	if ship_views.has(ship.id):
		return
	var ship_view := ShipView.new()
	_ships_node.add_child(ship_view)
	# The player's ships are drawn above the rivals.
	if ship.captain_id == runner.player_captain_id:
		ship_view.z_index = 1
	ship_view.setup(runner, art, ship.id, player_look)
	ship_views[ship.id] = ship_view


func _on_ticked(events: Array[GameEvent]) -> void:
	for e: GameEvent in events:
		if e.type == ShipPurchase.EVENT_SHIP_BOUGHT:
			var ship: Ship = runner.voyage.get_state().get_ship(int(e.data["ship_id"]))
			if ship != null:
				_add_ship_view(ship)


func _add_marker_layer() -> void:
	var marker := DestinationMarker.new()
	marker.name = "Route"
	marker.z_index = ViewConstants.Z_ROUTE
	marker.setup(runner)
	_add_layer(marker)


func _add_merchant_layer() -> void:
	var layer := MerchantLayer.new()
	layer.name = "Merchants"
	_add_layer(layer)
	layer.bind(runner, art)


func _add_battle_layer() -> void:
	var layer := BattleLayer.new()
	layer.name = "Battle"
	_add_layer(layer)
	layer.bind(runner, art)


func _add_event_layer() -> void:
	var layer := EventLayer.new()
	layer.name = "Events"
	_add_layer(layer)
	layer.bind(runner)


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


## After the camera: it needs the camera's zoom and the input's signal.
func _add_caption_layer() -> void:
	var layer := CaptionLayer.new()
	layer.name = "Captions"
	_add_layer(layer)
	layer.bind(runner, camera, input)
