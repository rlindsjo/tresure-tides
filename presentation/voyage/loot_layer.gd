class_name LootLayer
extends Node2D
## Crates, wrecks, claim flags, home docks and the player's known treasure.
## Which items show is decided by LootVisibility; this node only mirrors that
## list: it adds nodes for new keys, removes nodes for gone keys, and touches
## an existing node only when its owner changed. Nothing is rebuilt per tick.

## Longest side on screen, in tiles, of crates and wrecks.
const CRATE_TILES: float = 0.78
const WRECK_TILES: float = 1.0
const TREASURE_TILES: float = 0.8
## Tilt (radians) of a beached wreck.
const WRECK_TILT: float = 0.6
## Flags are drawn this many tiles tall (pole foot on the cell centre).
const FLAG_TILES: float = 0.9
## Pier under a home dock flag, in tiles.
const PIER_TILES: float = 0.9

var art: VoyageArt
var markers: LootMarkers = LootMarkers.new()
## key (LootVisibility.key_of) -> Node2D
var nodes: Dictionary = {}

var _runner: VoyageRunner
## key -> owner_slot last drawn
var _owner: Dictionary = {}


func bind(runner: VoyageRunner, new_art: VoyageArt) -> void:
	_runner = runner
	art = new_art
	z_index = ViewConstants.Z_LOOT
	runner.ticked.connect(_on_ticked)
	refresh()


func refresh() -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var items: Array[Dictionary] = LootVisibility.items_for(state, _runner.player_captain_id)
	var live: Dictionary = {}
	for item: Dictionary in items:
		var key: String = LootVisibility.key_of(item)
		live[key] = true
		if not nodes.has(key):
			_add(key, item)
		elif _owner[key] != item["owner_slot"]:
			_remove(key)
			_add(key, item)
	for key: String in nodes.keys():
		if not live.has(key):
			_remove(key)


func _on_ticked(_events: Array[GameEvent]) -> void:
	refresh()


func _add(key: String, item: Dictionary) -> void:
	var node: Node2D = _make(item)
	node.position = (Vector2(item["cell"]) + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX)
	if item["kind"] == LootVisibility.TREASURE:
		# Above the fog, whatever the layer's own z.
		node.z_as_relative = false
		node.z_index = ViewConstants.Z_KNOWN_TREASURE
	add_child(node)
	nodes[key] = node
	_owner[key] = item["owner_slot"]


func _remove(key: String) -> void:
	nodes[key].queue_free()
	nodes.erase(key)
	_owner.erase(key)


func _make(item: Dictionary) -> Node2D:
	match item["kind"]:
		LootVisibility.CRATE:
			var crate: Crate = _runner.voyage.get_state().crates.filter(
					func(c: Crate) -> bool: return c.id == item["id"])[0]
			return _sprite(art.crate_texture(crate.kind), CRATE_TILES)
		LootVisibility.WRECK:
			# Lying on its side on the sand: tilted and weathered.
			var wreck: Sprite2D = _sprite(art.wreck_texture(), WRECK_TILES)
			wreck.rotation = WRECK_TILT
			wreck.modulate = Color(0.8, 0.75, 0.7)
			return wreck
		LootVisibility.TREASURE:
			return _sprite(art.treasure_texture(), TREASURE_TILES)
		LootVisibility.CLAIM:
			return _claim_node(int(item["owner_slot"]))
		_:
			return _home_dock_node(int(item["owner_slot"]))


func _sprite(texture: Texture2D, tiles: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	var longest: float = maxf(texture.get_width(), texture.get_height())
	sprite.scale = Vector2.ONE * (tiles * float(ViewConstants.TILE_PX) / longest)
	return sprite


## Owner's flag on a pole, or the white pennant when unclaimed.
func _claim_node(owner_slot: int) -> Node2D:
	return _flag(owner_slot)


func _flag(slot: int) -> Sprite2D:
	var flag := Sprite2D.new()
	flag.texture = markers.flag_texture(slot) if slot >= 0 else markers.neutral_texture()
	flag.scale = Vector2.ONE * (FLAG_TILES * float(ViewConstants.TILE_PX) / float(LootMarkers.FLAG_H))
	flag.offset = Vector2(LootMarkers.FLAG_W * 0.5 - LootMarkers.POLE_X, -LootMarkers.FLAG_H * 0.5)
	return flag


## A pier with the owner's flag standing on it.
func _home_dock_node(slot: int) -> Node2D:
	var root := Node2D.new()
	root.add_child(_sprite(markers.pier_texture(), PIER_TILES))
	root.add_child(_flag(slot))
	return root
