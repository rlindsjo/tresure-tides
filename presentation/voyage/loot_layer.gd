class_name LootLayer
extends Node2D
## Crates, wrecks, claim flags, home docks and the player's known treasure.
## Which items show is decided by LootVisibility; this node only mirrors that
## list: it adds nodes for new keys, removes nodes for gone keys, and touches
## an existing node only when its owner changed. Nothing is rebuilt per tick.

## Longest side on screen, in tiles, of crates and wrecks.
const CRATE_TILES: float = 0.78
## Wood is one big log pile, about a tile wide.
const WOOD_TILES: float = 1.0
const WRECK_TILES: float = 1.0
const TREASURE_TILES: float = 0.8
## Tilt (radians) of a beached wreck.
const WRECK_TILT: float = 0.6
## Flags are drawn this many tiles tall (pole foot on the cell centre).
const FLAG_TILES: float = 0.9
## Pier under a home dock flag, in tiles.
const PIER_TILES: float = 0.9
## Pier piece centres, in tiles from the dock cell centre towards the land: the
## land piece spans 0.1-1.0 (sand to water's edge), the sea piece -0.8 to 0.1.
const PIER_LAND_OFFSET: float = 0.55
const PIER_SEA_OFFSET: float = -0.35
## Size (tiles) of a darker wooden crate on the pier.
const DOCK_CRATE_TILES: float = 0.28
## Fish sway up and down this far (tiles), this fast (radians per second).
const FISH_BOB_TILES: float = 0.15
const FISH_BOB_SPEED: float = 3.0
## Slow sideways drift (tiles, rad/s) and tail-wiggle swing (radians, rad/s).
const FISH_DRIFT_TILES: float = 0.2
const FISH_DRIFT_SPEED: float = 0.7
const FISH_WIGGLE_RAD: float = 0.2
const FISH_WIGGLE_SPEED: float = 9.0

var art: VoyageArt
var markers: LootMarkers = LootMarkers.new()
## key (LootVisibility.key_of) -> Node2D
var nodes: Dictionary = {}

var _runner: VoyageRunner
## key -> owner_slot last drawn
var _owner: Dictionary = {}
## key -> resting position of each fish node (they move around it)
var _fish: Dictionary = {}
var _time: float = 0.0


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
	if node.has_meta("fish"):
		_fish[key] = node.position


func _remove(key: String) -> void:
	_fish.erase(key)
	nodes[key].queue_free()
	nodes.erase(key)
	_owner.erase(key)


func _make(item: Dictionary) -> Node2D:
	match item["kind"]:
		LootVisibility.CRATE:
			var crate: Crate = _runner.voyage.get_state().crates.filter(
					func(c: Crate) -> bool: return c.id == item["id"])[0]
			var is_wood: bool = crate.kind == "wood"
			var sprite: Sprite2D = _sprite(
					art.log_texture() if is_wood else art.crate_texture(crate.kind),
					WOOD_TILES if is_wood else CRATE_TILES)
			if crate.kind == "fish":
				sprite.set_meta("fish", true)
			return sprite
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
			return _home_dock_node(int(item["owner_slot"]), item["cell"])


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


## One connected pier in two pieces: a land piece from the sand to the water's
## edge and a sea piece out towards the mooring cell. It points from the dock
## towards the nearest land (`pier_direction`). One to three darker wooden
## crates stand on the beach end, and the owner's flag at the mooring.
func _home_dock_node(slot: int, cell: Vector2i) -> Node2D:
	var root := Node2D.new()
	var tile: float = float(ViewConstants.TILE_PX)
	var dir: Vector2 = Vector2(pier_direction(_runner.voyage.get_state().map, cell))
	for offset: float in [PIER_LAND_OFFSET, PIER_SEA_OFFSET]:
		var piece: Sprite2D = _sprite(markers.pier_texture(), PIER_TILES)
		piece.position = dir * offset * tile
		piece.rotation = dir.angle()
		root.add_child(piece)
	var across: Vector2 = Vector2(-dir.y, dir.x)
	for i in dock_crate_count(cell):
		var crate: Sprite2D = _sprite(art.crate_texture("wood"), DOCK_CRATE_TILES)
		crate.modulate = Color(0.62, 0.55, 0.5)
		# Two side by side across the pier, a third beside them towards the sea.
		var spot := Vector2(float(i % 2) - 0.5, -float(i >> 1)) * 0.32
		crate.position = (dir * (PIER_LAND_OFFSET + 0.1 + spot.y) + across * (0.2 + spot.x)) * tile
		root.add_child(crate)
	root.add_child(_flag(slot))
	return root


## Unit step from a dock cell towards the nearest land: an orthogonal land
## neighbour (north, east, south, west), else north.
static func pier_direction(map: SeaMap, dock: Vector2i) -> Vector2i:
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var next: Vector2i = dock + step
		if map.in_bounds(next) and not map.is_sailable(next):
			return step
	return Vector2i(0, -1)


## How many crates stand on the pier at this dock: 1 to 3, fixed per cell.
static func dock_crate_count(cell: Vector2i) -> int:
	return 1 + posmod(cell.x * 7 + cell.y * 13, 3)


## Vertical sway of a fish at `time` seconds, in tiles (`phase` offsets each fish).
static func fish_bob(time: float, phase: float) -> float:
	return sin(time * FISH_BOB_SPEED + phase) * FISH_BOB_TILES


## Slow sideways drift of a fish at `time` seconds, in tiles.
static func fish_drift(time: float, phase: float) -> float:
	return sin(time * FISH_DRIFT_SPEED + phase * 1.7) * FISH_DRIFT_TILES


## Tail-wiggle rotation of a fish at `time` seconds, in radians.
static func fish_wiggle(time: float, phase: float) -> float:
	return sin(time * FISH_WIGGLE_SPEED + phase * 2.3) * FISH_WIGGLE_RAD


func _process(delta: float) -> void:
	_time += delta
	for key: String in _fish.keys():
		var node: Node2D = nodes[key]
		var phase: float = float(key.hash() % 628) * 0.01
		var rest: Vector2 = _fish[key]
		node.position = rest + Vector2(fish_drift(_time, phase), fish_bob(_time, phase)) * float(ViewConstants.TILE_PX)
		node.rotation = fish_wiggle(_time, phase)
