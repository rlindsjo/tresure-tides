class_name HarbourPropLayer
extends Node2D
## Small flair on every harbour island: hut, lantern, barrels, signpost, bobbing
## buoys at the dock and a shipyard with a hammer (every harbour island sells
## ships once claimed; the claim flag already shows the owner). Presentation
## only. Built once; the fog layer above hides what is not yet revealed. Only
## the buoys and the hammer move, so the cost is a handful of sprites.

## Longest side on screen, in tiles, per prop kind.
const PROP_TILES: Dictionary = {
	"hut": 0.95, "lantern": 0.7, "barrels": 0.7, "signpost": 0.7,
	"buoy": 0.28, "shipyard": 1.5,
}
const HAMMER_TILES: float = 0.3
const BUOY_BOB_TILES: float = 0.05
const BUOY_BOB_SPEED: float = 2.5
const HAMMER_SWING_RAD: float = 0.7
const HAMMER_SPEED: float = 6.0

var art: HarbourPropArt = HarbourPropArt.new()
## Plans per island id (kept for tests): id -> Array[Dictionary].
var plans: Dictionary = {}
## Every prop sprite, hammers included.
var sprite_count: int = 0

var _moving: Array[Dictionary] = []
var _time: float = 0.0


## The plan is a start-of-voyage snapshot of the loot cells (later loot is drawn
## above the props anyway).
func bind(state: VoyageState) -> void:
	z_index = ViewConstants.Z_LOOT - 1
	var blocked: Dictionary = {}
	for crate: Crate in state.crates:
		blocked[crate.tile] = true
	for wreck: Wreck in state.wrecks:
		blocked[wreck.tile] = true
	for spot: TreasureSpot in state.treasure:
		blocked[spot.tile] = true
	for island: IslandSite in state.map.islands:
		if not island.harbour:
			continue
		var plan: Array[Dictionary] = HarbourPropPlan.plan(island,
				LootVisibility.flag_cell(island), blocked,
				LootLayer.pier_direction(state.map, island.dock))
		plans[island.id] = plan
		for prop: Dictionary in plan:
			_add_prop(str(prop["kind"]), prop["pos"], island.id)


func _add_prop(kind: String, pos: Vector2, island_id: int) -> void:
	var tile: float = float(ViewConstants.TILE_PX)
	var sprite := Sprite2D.new()
	sprite.texture = art.texture(kind)
	var longest: float = maxf(sprite.texture.get_width(), sprite.texture.get_height())
	sprite.scale = Vector2.ONE * (float(PROP_TILES[kind]) * tile / longest)
	sprite.position = pos * tile
	add_child(sprite)
	sprite_count += 1
	var phase: float = float(island_id) * 1.3 + pos.x
	if kind == HarbourPropPlan.BUOY:
		_moving.append({"node": sprite, "kind": kind, "rest": sprite.position, "phase": phase})
	elif kind == HarbourPropPlan.SHIPYARD:
		var hammer := Sprite2D.new()
		hammer.texture = art.texture("hammer")
		hammer.scale = Vector2.ONE * (HAMMER_TILES * tile / float(hammer.texture.get_height()))
		hammer.position = sprite.position + Vector2(0.55, -0.1) * tile
		add_child(hammer)
		sprite_count += 1
		_moving.append({"node": hammer, "kind": "hammer", "rest": hammer.position, "phase": phase})


## Vertical bob of a buoy at `time` seconds, in tiles.
static func buoy_bob(time: float, phase: float) -> float:
	return sin(time * BUOY_BOB_SPEED + phase) * BUOY_BOB_TILES


## Swing of the shipyard hammer at `time` seconds, in radians (0 to the maximum).
static func hammer_angle(time: float, phase: float) -> float:
	return maxf(0.0, sin(time * HAMMER_SPEED + phase)) * HAMMER_SWING_RAD


func _process(delta: float) -> void:
	_time += delta
	for m: Dictionary in _moving:
		var node: Node2D = m["node"]
		if m["kind"] == HarbourPropPlan.BUOY:
			node.position = Vector2(m["rest"]) + Vector2(0.0, buoy_bob(_time, float(m["phase"])) * float(ViewConstants.TILE_PX))
		else:
			node.rotation = -hammer_angle(_time, float(m["phase"]))
