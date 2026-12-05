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

## TODO(T1): replace by ViewConstants.TILE_PX when T1 merges.
const TILE_PX: int = 64

var runner: VoyageRunner
## VoyageArt (T1); typed loosely until that class exists.
var art: Object
var layers: Array[Node] = []


func setup(new_runner: VoyageRunner, new_art: Object) -> void:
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
	pass  # TODO(T1): _add_layer(TerrainLayer.new()) built from the voyage map.


func _add_loot_layer() -> void:
	var layer := LootLayer.new()
	_add_layer(layer)
	layer.bind(runner, art as VoyageArt)


func _add_ships_layer() -> void:
	pass  # T5


func _add_route_layer() -> void:
	pass  # T5


func _add_fog_layer() -> void:
	var layer := FogLayer.new()
	_add_layer(layer)
	layer.bind(runner)


func _add_camera() -> void:
	pass  # T5
