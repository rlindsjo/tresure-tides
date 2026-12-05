class_name LootLayer
extends Node2D
## Crates, wrecks, claim flags, home docks and the player's known treasure.
## Which items show is decided by LootVisibility; this node only mirrors that
## list: it adds nodes for new keys, removes nodes for gone keys, and touches
## an existing node only when its owner changed. Nothing is rebuilt per tick.

## Longest side on screen, in tiles, of crates and wrecks.
const CRATE_TILES: float = 0.6
const WRECK_TILES: float = 1.0
const TREASURE_TILES: float = 0.8
## Claim flags are 6x22 px pennants in the pack; drawn this much larger.
const FLAG_SCALE: float = 3.2
const NEUTRAL_TILES: float = 0.8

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
			return _sprite(art.wreck_texture(), WRECK_TILES)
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


## Owner's flag on a pole, or the neutral ring when unclaimed.
func _claim_node(owner_slot: int) -> Node2D:
	if owner_slot < 0:
		return _sprite(markers.neutral_texture(), NEUTRAL_TILES)
	return _flag(owner_slot)


func _flag(slot: int) -> Sprite2D:
	var flag := Sprite2D.new()
	flag.texture = art.flag_texture(slot)
	flag.scale = Vector2.ONE * FLAG_SCALE
	flag.offset = Vector2(0.0, -flag.texture.get_height() * 0.5)  # foot on the cell centre
	return flag


func _home_dock_node(slot: int) -> Node2D:
	var pier: Sprite2D = _sprite(markers.pier_texture(), 0.9)
	pier.add_child(_flag_on_pier(slot))
	return pier


func _flag_on_pier(slot: int) -> Sprite2D:
	var flag: Sprite2D = _flag(slot)
	# Child of a scaled pier: undo its scale so the flag size matches claims.
	flag.scale = Vector2.ONE * FLAG_SCALE * (1.0 / (0.9 * float(ViewConstants.TILE_PX) / 32.0))
	return flag
