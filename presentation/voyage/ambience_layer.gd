class_name AmbienceLayer
extends Node2D
## Slow, purely decorative life over the voyage: foam, shimmer and sea sparkle
## (under the loot, redrawn once per tick), then drifting cloud shadows and a few
## gulls (over the ships, under the fog). Time comes from the simulation tick, so a
## pause freezes it and a replay gives the same frames. Without a runner, call
## set_tick(). Switch it all off with ViewConstants.AMBIENCE_ENABLED.

const SHIMMER_COLOR: Color = Color(1, 1, 1, 0.55)
const SPARKLE_COLOR: Color = Color(1, 1, 0.92, 0.9)
const FOAM_COLOR: Color = Color(1, 1, 1, 1)
const FOAM_SOFT_WIDTH: float = 7.0
const FOAM_SOFT_ALPHA: float = 0.3
const FOAM_CORE_WIDTH: float = 3.0
const SHIMMER_OFFSET_PX: float = 28.0
const Z_SHIMMER: int = 2
const Z_SKY: int = 25

var _runner: VoyageRunner
var _tick: int = 0
var _alpha: float = 0.0
var _sea_tick: int = -1
var _time: float = -1.0
var _world: Vector2 = Vector2.ZERO
var _seed: int = 0
## One child per foam slot, drawn once; only its self_modulate.a changes.
var _foam: Array[Node2D] = []
var _shimmer_points: PackedVector2Array = PackedVector2Array()
var _shimmer_lines: PackedVector2Array = PackedVector2Array()
var _shimmer_colors: PackedColorArray = PackedColorArray()
var _sparkle_points: PackedVector2Array = PackedVector2Array()
var _sparkle_lines: PackedVector2Array = PackedVector2Array()
var _sparkle_colors: PackedColorArray = PackedColorArray()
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
	_build_foam(map)
	var rim: Array[PackedVector2Array] = []
	for loop: PackedVector2Array in CoastShape.loops(map):
		rim.append_array(Geometry2D.offset_polygon(CoastShape.shape(loop), SHIMMER_OFFSET_PX, Geometry2D.JOIN_ROUND))
	_shimmer_points = AmbienceMotion.pick_points(rim, AmbienceMotion.MAX_SHIMMERS, _seed)
	_shimmer_lines = _lines_at(_shimmer_points, [Vector2(-7, 0), Vector2(7, 0), Vector2(-3, 5), Vector2(3, 5)])
	_shimmer_colors.resize(_shimmer_points.size() * 2)
	_sparkle_points = AmbienceGeometry.sea_points(map, AmbienceMotion.MAX_SPARKLES, _seed)
	_sparkle_lines = _lines_at(_sparkle_points, [Vector2(-6, 0), Vector2(6, 0), Vector2(0, -6), Vector2(0, 6)])
	_sparkle_colors.resize(_sparkle_points.size() * 2)
	_gull_anchors = AmbienceGeometry.gull_anchors(map, AmbienceMotion.MAX_GULLS, _seed + 1)
	_sea_tick = -1
	_time = -1.0
	set_process(ViewConstants.AMBIENCE_ENABLED)
	visible = ViewConstants.AMBIENCE_ENABLED
	_refresh()


## Entering the tree turns processing on, so the off-switch is applied again here.
func _ready() -> void:
	set_process(ViewConstants.AMBIENCE_ENABLED)


func _build_foam(map: SeaMap) -> void:
	for old: Node2D in _foam:
		old.free()
	_foam.clear()
	for lines: PackedVector2Array in AmbienceGeometry.foam(map):
		var slot := Node2D.new()
		slot.show_behind_parent = true  # under the shimmer and sparkle
		if not lines.is_empty():
			slot.draw.connect(_draw_foam.bind(slot, lines))
		_sea.add_child(slot)
		_foam.append(slot)


static func _draw_foam(slot: Node2D, lines: PackedVector2Array) -> void:
	slot.draw_multiline(lines, Color(FOAM_COLOR, FOAM_SOFT_ALPHA), FOAM_SOFT_WIDTH)
	slot.draw_multiline(lines, FOAM_COLOR, FOAM_CORE_WIDTH)


## Takes the time from this runner's tick from now on.
func bind(runner: VoyageRunner) -> void:
	_runner = runner
	_refresh()


## Sets the time by hand, for scenes without a runner (a bound runner overrides it).
func set_tick(tick: int, alpha: float = 0.0) -> void:
	_tick = tick
	_alpha = alpha
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


## Queues only what changed: the sea once per tick, the sky when time moved.
func _refresh() -> void:
	if _runner != null and _runner.voyage != null:
		_tick = _runner.voyage.get_state().tick
		_alpha = _runner.alpha()
	if _tick != _sea_tick:
		_sea_tick = _tick
		var sea_time: float = AmbienceMotion.time_from_tick(_tick)
		for slot in _foam.size():
			@warning_ignore("integer_division")
			_foam[slot].self_modulate.a = AmbienceMotion.foam_alpha(slot / AmbienceGeometry.FOAM_GROUPS,
					slot % AmbienceGeometry.FOAM_GROUPS, sea_time)
		_sea.queue_redraw()
	var t: float = AmbienceMotion.time_from_tick(_tick, _alpha)
	if t != _time:
		_time = t
		_sky.queue_redraw()


## Two line segments per point (four offsets), as draw_multiline point pairs.
static func _lines_at(points: PackedVector2Array, offsets: Array[Vector2]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		for o: Vector2 in offsets:
			out.append(p + o)
	return out


func _draw_sea() -> void:
	var t: float = AmbienceMotion.time_from_tick(_sea_tick)
	if not _shimmer_points.is_empty():
		for i in _shimmer_points.size():
			var c := Color(SHIMMER_COLOR, SHIMMER_COLOR.a * AmbienceMotion.shimmer_alpha(i, t, _seed))
			_shimmer_colors[i * 2] = c
			_shimmer_colors[i * 2 + 1] = c
		_sea.draw_multiline_colors(_shimmer_lines, _shimmer_colors, 2.0)
	if not _sparkle_points.is_empty():
		for i in _sparkle_points.size():
			var c := Color(SPARKLE_COLOR, SPARKLE_COLOR.a * AmbienceMotion.sparkle_alpha(i, t, _seed))
			_sparkle_colors[i * 2] = c
			_sparkle_colors[i * 2 + 1] = c
		_sea.draw_multiline_colors(_sparkle_lines, _sparkle_colors, 2.0)


func _draw_sky() -> void:
	for i in AmbienceMotion.MAX_CLOUDS:
		AmbiencePainter.paint_cloud(_sky, AmbienceMotion.cloud_center(i, _time, _world, _seed),
				AmbienceMotion.cloud_radius(i, _seed))
	for i in _gull_anchors.size():
		AmbiencePainter.paint_gull(_sky, _gull_anchors[i], i, _time, _seed)
