class_name AmbienceLayer
extends Node2D
## Slow, purely decorative life over the voyage: wave shimmer along the coasts
## (under the loot), then drifting cloud shadows and a few gulls (over the ships,
## under the fog). Presentation only: it reads the map once and the clock, never
## the simulation. Switch it all off with ViewConstants.AMBIENCE_ENABLED.

const SHIMMER_COLOR: Color = Color(1, 1, 1, 0.55)
const CLOUD_COLOR: Color = Color(0.05, 0.12, 0.2, 0.09)
const GULL_COLOR: Color = Color(1, 1, 1, 0.95)
const GULL_SHADOW: Color = Color(0, 0.1, 0.2, 0.18)
const SHIMMER_OFFSET_PX: float = 14.0
const CLOUD_SEGMENTS: int = 20
const Z_SHIMMER: int = 2
const Z_SKY: int = 25

var _time: float = 0.0
var _world: Vector2 = Vector2.ZERO
var _seed: int = 0
var _shimmer_points: PackedVector2Array = PackedVector2Array()
var _gull_anchors: PackedVector2Array = PackedVector2Array()
var _sea: Node2D
var _sky: Node2D


func _init() -> void:
	name = "Ambience"
	_sea = Node2D.new()
	_sea.z_index = Z_SHIMMER
	_sea.draw.connect(_draw_sea)
	add_child(_sea)
	_sky = Node2D.new()
	_sky.z_index = Z_SKY
	_sky.draw.connect(_draw_sky)
	add_child(_sky)


func build(map: SeaMap) -> void:
	_world = Vector2(map.width, map.height) * float(ViewConstants.TILE_PX)
	_seed = map.seed
	var rim: Array[PackedVector2Array] = []
	for loop: PackedVector2Array in CoastShape.loops(map):
		var shape: PackedVector2Array = CoastShape.shape(loop)
		for outer: PackedVector2Array in Geometry2D.offset_polygon(shape, SHIMMER_OFFSET_PX, Geometry2D.JOIN_ROUND):
			rim.append(outer)
	_shimmer_points = AmbienceMotion.pick_points(rim, AmbienceMotion.MAX_SHIMMERS, _seed)
	_gull_anchors = AmbienceMotion.pick_points(rim, AmbienceMotion.MAX_GULLS, _seed + 1)
	set_process(ViewConstants.AMBIENCE_ENABLED)
	visible = ViewConstants.AMBIENCE_ENABLED


func _process(delta: float) -> void:
	_time += delta
	_sea.queue_redraw()
	_sky.queue_redraw()


func _draw_sea() -> void:
	for i in _shimmer_points.size():
		var a: float = AmbienceMotion.shimmer_alpha(i, _time, _seed)
		if a <= 0.02:
			continue
		var p: Vector2 = _shimmer_points[i]
		var c := Color(SHIMMER_COLOR, SHIMMER_COLOR.a * a)
		_sea.draw_line(p + Vector2(-7, 0), p + Vector2(7, 0), c, 2.0)
		_sea.draw_line(p + Vector2(-3, 5), p + Vector2(3, 5), c, 1.5)


func _draw_sky() -> void:
	for i in AmbienceMotion.MAX_CLOUDS:
		var center: Vector2 = AmbienceMotion.cloud_center(i, _time, _world, _seed)
		var r: Vector2 = AmbienceMotion.cloud_radius(i, _seed)
		var pts := PackedVector2Array()
		for k in CLOUD_SEGMENTS:
			var ang: float = TAU * float(k) / float(CLOUD_SEGMENTS)
			pts.append(center + Vector2(cos(ang) * r.x, sin(ang) * r.y))
		_sky.draw_colored_polygon(pts, CLOUD_COLOR)
	for i in _gull_anchors.size():
		_draw_gull(i)


func _draw_gull(i: int) -> void:
	var p: Vector2 = AmbienceMotion.gull_position(_gull_anchors[i], i, _time, _seed)
	var heading: float = AmbienceMotion.gull_heading(_gull_anchors[i], i, _time, _seed)
	var flap: float = AmbienceMotion.gull_flap(i, _time, _seed)
	var side: Vector2 = Vector2.from_angle(heading + PI * 0.5)
	var back: Vector2 = -Vector2.from_angle(heading)
	var tip: float = 9.0 + flap * 3.0
	var droop: float = 4.0 - flap * 4.0
	var shadow_at: Vector2 = p + Vector2(0, 16)
	_sky.draw_line(shadow_at - side * 8.0, shadow_at + side * 8.0, GULL_SHADOW, 2.0)
	_sky.draw_line(p, p + side * tip + back * droop, GULL_COLOR, 2.5)
	_sky.draw_line(p, p - side * tip + back * droop, GULL_COLOR, 2.5)
