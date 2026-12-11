class_name HarbourView
extends Node2D
## View-only harbour: the island, the 9 plots, a building on each built plot
## (art grows with level; a scaffold while under first construction) and the
## resource counters. Reads a HarbourState, never changes it. Drawn in the
## 960 x 600 design space of HarbourLayout.

const PACK: String = "res://assets/kenney_pirate-pack/"
const SEA: Color = Color(0.12, 0.38, 0.62)
const SAND: Color = Color(0.93, 0.84, 0.6)
const SAND_RIM: Color = Color(0.75, 0.65, 0.45)
const GRASS: Color = Color(0.3, 0.7, 0.35)
const WALL: Color = Color(0.62, 0.7, 0.7)
const WOOD: Color = Color(0.6, 0.4, 0.2)
const ROOF: Color = Color(0.75, 0.3, 0.25)
const PLOT_OUTLINE: Color = Color(1.0, 1.0, 1.0, 0.35)
## Kenney tile numbers used (Tiles/tile_NN.png): round stone tower, rock.
const TOWER_TILE: int = 13
const ROCK_TILE: int = 65

var state: HarbourState
var _tiles: Dictionary = {}


func setup(harbour: HarbourState) -> void:
	state = harbour
	queue_redraw()


## Redraw after the state changed (a build finished, stock moved).
func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	draw_rect(Rect2(Vector2.ZERO, HarbourLayout.SIZE), SEA)
	_draw_island()
	for plot: int in BuildingData.PLOT_COUNT:
		_draw_plot(plot)
	_draw_counters()


func _draw_island() -> void:
	var pts := PackedVector2Array()
	var steps: int = 64
	for i: int in steps:
		var a: float = TAU * float(i) / float(steps)
		var wobble: float = 1.0 + 0.03 * sin(a * 5.0) + 0.02 * cos(a * 3.0)
		pts.append(HarbourLayout.ISLAND_CENTER + Vector2(cos(a), sin(a)) * HarbourLayout.ISLAND_RADIUS * wobble)
	draw_colored_polygon(pts, SAND_RIM)
	draw_colored_polygon(_scaled(pts, 0.95), SAND)
	draw_colored_polygon(_scaled(pts, 0.72), GRASS)


func _scaled(pts: PackedVector2Array, factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(HarbourLayout.ISLAND_CENTER + (p - HarbourLayout.ISLAND_CENTER) * factor)
	return out


func _draw_plot(plot: int) -> void:
	var rect: Rect2 = HarbourLayout.plot_rect(plot)
	var b: HarbourBuilding = state.building_on_plot(plot)
	if b == null:
		_draw_empty_plot(plot, rect)
		return
	_draw_building(b, rect)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(-20.0, rect.size.y + 14.0),
			HarbourLayout.label_for(b), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x + 40.0, 14, Color.WHITE)


func _draw_empty_plot(plot: int, rect: Rect2) -> void:
	if BuildingData.is_decor_plot(plot):
		if state.statues.has(plot):
			_draw_statue(rect)
		else:
			_draw_tile(ROCK_TILE, rect.get_center(), 0.7)
		return
	draw_rect(rect.grow(-6.0), PLOT_OUTLINE, false, 2.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0.0, rect.size.y * 0.55), "free plot",
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, PLOT_OUTLINE)


func _draw_statue(rect: Rect2) -> void:
	var c: Vector2 = rect.get_center()
	draw_rect(Rect2(c + Vector2(-18.0, 14.0), Vector2(36.0, 12.0)), WALL.darkened(0.2))
	draw_rect(Rect2(c + Vector2(-9.0, -22.0), Vector2(18.0, 38.0)), WALL)
	draw_circle(c + Vector2(0.0, -28.0), 10.0, WALL.lightened(0.1))


## One body per building type; height grows with level, a scaffold at level 0.
func _draw_building(b: HarbourBuilding, rect: Rect2) -> void:
	var c: Vector2 = rect.get_center()
	var n: int = HarbourLayout.storeys(b)
	if n == 0:
		_draw_scaffold(c)
		return
	match b.id:
		BuildingData.DOCK:
			_draw_dock(c, n)
		BuildingData.LIGHTHOUSE:
			_draw_tower(c, n)
		BuildingData.LUMBER_CAMP:
			_draw_hut(c, n, WOOD)
			draw_circle(c + Vector2(30.0, 22.0), 7.0, WOOD.lightened(0.2))
		BuildingData.FISHERY:
			_draw_hut(c, n, Color(0.35, 0.55, 0.75))
			draw_line(c + Vector2(-40.0, 28.0), c + Vector2(40.0, 28.0), WOOD, 3.0)
		BuildingData.SHIPYARD:
			_draw_hut(c, n, WOOD.darkened(0.2))
			draw_rect(Rect2(c + Vector2(-44.0, 24.0), Vector2(88.0, 6.0)), WOOD)
		BuildingData.MAP_MAKER:
			_draw_hut(c, n, Color(0.85, 0.75, 0.45))
		BuildingData.TAVERN:
			_draw_hut(c, n, ROOF.darkened(0.1))
		_:
			_draw_hut(c, n, WALL)


func _draw_hut(c: Vector2, n: int, body: Color) -> void:
	var h: float = 22.0 + 12.0 * float(n)
	var base := Rect2(c + Vector2(-32.0, 24.0 - h), Vector2(64.0, h))
	draw_rect(base, body)
	draw_rect(base, body.darkened(0.4), false, 2.0)
	var roof := PackedVector2Array([base.position + Vector2(-8.0, 0.0),
		base.position + Vector2(base.size.x + 8.0, 0.0), base.position + Vector2(base.size.x * 0.5, -22.0)])
	draw_colored_polygon(roof, ROOF)
	draw_rect(Rect2(c + Vector2(-6.0, 6.0), Vector2(12.0, 18.0)), body.darkened(0.5))


func _draw_tower(c: Vector2, n: int) -> void:
	for i: int in n:
		_draw_tile(TOWER_TILE, c + Vector2(0.0, 24.0 - 38.0 * float(i)), 0.6)
	draw_circle(c + Vector2(0.0, 24.0 - 38.0 * float(n - 1) - 24.0), 6.0, Color(1.0, 0.9, 0.4))


func _draw_dock(c: Vector2, n: int) -> void:
	draw_rect(Rect2(c + Vector2(-30.0, -24.0), Vector2(60.0, 34.0)), WOOD.darkened(0.2))
	for i: int in n + 1:
		var half: float = 8.0 + 12.0 * float(n)
		draw_rect(Rect2(c + Vector2(-half, 10.0 + 12.0 * float(i)), Vector2(half * 2.0, 10.0)),
				WOOD.lightened(0.1 * float(i)))


func _draw_scaffold(c: Vector2) -> void:
	for dx: float in [-28.0, 28.0]:
		draw_line(c + Vector2(dx, 24.0), c + Vector2(dx, -20.0), WOOD, 4.0)
	draw_line(c + Vector2(-28.0, -4.0), c + Vector2(28.0, -4.0), WOOD, 4.0)
	draw_line(c + Vector2(-28.0, -20.0), c + Vector2(28.0, 24.0), WOOD, 3.0)


func _draw_tile(number: int, center: Vector2, scale_factor: float) -> void:
	var tex: Texture2D = _tile(number)
	var size: Vector2 = tex.get_size() * scale_factor
	draw_texture_rect(tex, Rect2(center - size * 0.5, size), false)


func _tile(number: int) -> Texture2D:
	if not _tiles.has(number):
		_tiles[number] = load(PACK + "Tiles/tile_%02d.png" % number)
	return _tiles[number]


func _draw_counters() -> void:
	var lines: Array[String] = HarbourLayout.counter_lines(state)
	var panel := Rect2(12.0, 12.0, 150.0, 18.0 * float(lines.size()) + 14.0)
	draw_rect(panel, PanelStyle.FILL)
	draw_rect(panel, PanelStyle.BORDER, false, 2.0)
	for i: int in lines.size():
		draw_string(ThemeDB.fallback_font, panel.position + Vector2(10.0, 22.0 + 18.0 * float(i)), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
