class_name HarbourBuildingArt
extends RefCounted
## Code-drawn harbour buildings, one look per type and level (1..3), inside a
## 100 x 100 plot. Presentation only. `draw` paints onto any CanvasItem so the
## view and tests can share it. The lighthouse reuses a Kenney stone tower tile
## (HarbourView.TOWER_TILE); the rest is shapes, because the pack has no
## building tiles (see "Harbour buildings art" in docs/questions.md).

const WOOD: Color = Color(0.6, 0.4, 0.2)
const PLANK: Color = Color(0.72, 0.52, 0.3)
const STONE: Color = Color(0.66, 0.7, 0.72)
const RED: Color = Color(0.78, 0.28, 0.24)
const BLUE: Color = Color(0.3, 0.5, 0.75)
const CREAM: Color = Color(0.93, 0.87, 0.62)
const DARK: Color = Color(0.2, 0.14, 0.1)
const GOLD: Color = Color(1.0, 0.88, 0.35)
const WINDOW: Color = Color(1.0, 0.9, 0.5)

## Wall colour of each type (also tells the types apart in tests).
const BODY: Dictionary = {
	BuildingData.DOCK: Color(0.45, 0.3, 0.17),
	BuildingData.SHIPYARD: Color(0.5, 0.34, 0.2),
	BuildingData.LUMBER_CAMP: Color(0.55, 0.38, 0.2),
	BuildingData.FISHERY: Color(0.35, 0.55, 0.75),
	BuildingData.LIGHTHOUSE: Color(0.96, 0.95, 0.9),
	BuildingData.MAP_MAKER: Color(0.85, 0.75, 0.45),
	BuildingData.TAVERN: Color(0.7, 0.45, 0.3),
}


## Draws `id` at `level` (clamped to 1..its max level) with the plot centre at `c`.
static func draw(ci: CanvasItem, id: String, level: int, c: Vector2, tower: Texture2D = null) -> void:
	var n: int = clampi(level, 1, BuildingData.max_level(id) if BuildingData.exists(id) else 3)
	match id:
		BuildingData.DOCK:
			_dock(ci, c, n)
		BuildingData.SHIPYARD:
			_shipyard(ci, c, n)
		BuildingData.LUMBER_CAMP:
			_lumber(ci, c, n)
		BuildingData.FISHERY:
			_fishery(ci, c, n)
		BuildingData.LIGHTHOUSE:
			_lighthouse(ci, c, n, tower)
		BuildingData.MAP_MAKER:
			_map_maker(ci, c, n)
		BuildingData.TAVERN:
			_tavern(ci, c, n)
		_:
			_house(ci, c + Vector2(0.0, 24.0), 64.0, 40.0, STONE, RED)


## Scaffold of a building under first construction.
static func draw_scaffold(ci: CanvasItem, c: Vector2) -> void:
	for dx: float in [-28.0, 28.0]:
		ci.draw_line(c + Vector2(dx, 24.0), c + Vector2(dx, -20.0), WOOD, 4.0)
	ci.draw_line(c + Vector2(-28.0, -4.0), c + Vector2(28.0, -4.0), WOOD, 4.0)
	ci.draw_line(c + Vector2(-28.0, -20.0), c + Vector2(28.0, 24.0), WOOD, 3.0)
	ci.draw_rect(Rect2(c + Vector2(-34.0, 24.0), Vector2(68.0, 5.0)), PLANK)


## A gabled house with its base line at `base` (bottom centre).
static func _house(ci: CanvasItem, base: Vector2, w: float, h: float, wall: Color, roof: Color) -> void:
	var body := Rect2(base + Vector2(-w * 0.5, -h), Vector2(w, h))
	ci.draw_rect(body, wall)
	ci.draw_rect(body, wall.darkened(0.45), false, 2.0)
	var top := PackedVector2Array([body.position + Vector2(-7.0, 1.0),
		body.position + Vector2(w + 7.0, 1.0), body.position + Vector2(w * 0.5, -h * 0.5)])
	ci.draw_colored_polygon(top, roof)
	ci.draw_polyline(PackedVector2Array([top[0], top[2], top[1]]), roof.darkened(0.45), 2.0)
	ci.draw_rect(Rect2(base + Vector2(-5.0, -16.0), Vector2(10.0, 16.0)), DARK)


static func _window(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_rect(Rect2(at - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), WINDOW)
	ci.draw_rect(Rect2(at - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), DARK, false, 1.0)


static func _flag(ci: CanvasItem, pole_base: Vector2, height: float, color: Color) -> void:
	ci.draw_line(pole_base, pole_base + Vector2(0.0, -height), DARK, 2.0)
	ci.draw_colored_polygon(PackedVector2Array([pole_base + Vector2(0.0, -height),
		pole_base + Vector2(14.0, -height + 5.0), pole_base + Vector2(0.0, -height + 10.0)]), color)


## Level 1 a short jetty, 2 wider with a flag, 3 a wide pier with a crane.
static func _dock(ci: CanvasItem, c: Vector2, n: int) -> void:
	var half: float = 14.0 + 7.0 * float(n)
	ci.draw_rect(Rect2(c + Vector2(-half, -26.0), Vector2(half * 2.0, 50.0 + 6.0 * float(n))), WOOD.darkened(0.25))
	for i: int in 4 + 2 * n:
		var y: float = -26.0 + 8.0 * float(i)
		ci.draw_rect(Rect2(c + Vector2(-half, y), Vector2(half * 2.0, 6.0)), PLANK.lightened(0.04 * float(i % 3)))
	for dx: float in [-half, half - 5.0]:
		ci.draw_rect(Rect2(c + Vector2(dx, -30.0), Vector2(5.0, 10.0)), DARK)
	if n >= 2:
		_flag(ci, c + Vector2(half - 2.0, -26.0), 20.0, RED)
	if n >= 3:
		ci.draw_line(c + Vector2(-half + 6.0, -24.0), c + Vector2(-half + 6.0, -46.0), DARK, 4.0)
		ci.draw_line(c + Vector2(-half + 6.0, -46.0), c + Vector2(-half + 26.0, -42.0), DARK, 3.0)
		ci.draw_line(c + Vector2(-half + 26.0, -42.0), c + Vector2(-half + 26.0, -34.0), GOLD, 2.0)
		ci.draw_rect(Rect2(c + Vector2(half - 20.0, -14.0), Vector2(12.0, 12.0)), WOOD.lightened(0.1))


## A shed with a ship hull on slips; a mast at level 2, a pennant at 3.
static func _shipyard(ci: CanvasItem, c: Vector2, n: int) -> void:
	var base: Vector2 = c + Vector2(0.0, 26.0)
	_house(ci, base + Vector2(-14.0, 0.0), 44.0 + 4.0 * float(n), 30.0 + 4.0 * float(n), BODY[BuildingData.SHIPYARD], BLUE)
	var hull_w: float = 14.0 + 5.0 * float(n)
	var hull := PackedVector2Array([base + Vector2(14.0, -12.0),
		base + Vector2(14.0 + hull_w, -12.0), base + Vector2(10.0 + hull_w, -2.0), base + Vector2(18.0, -2.0)])
	ci.draw_colored_polygon(hull, PLANK)
	ci.draw_polyline(PackedVector2Array([hull[0], hull[1], hull[2], hull[3], hull[0]]), DARK, 2.0)
	ci.draw_line(base + Vector2(10.0, 2.0), base + Vector2(22.0 + hull_w, 2.0), WOOD, 3.0)
	if n >= 2:
		var mx: float = 14.0 + hull_w * 0.5
		ci.draw_line(base + Vector2(mx, -12.0), base + Vector2(mx, -36.0), DARK, 2.0)
		ci.draw_colored_polygon(PackedVector2Array([base + Vector2(mx + 2.0, -34.0),
			base + Vector2(mx + 2.0, -16.0), base + Vector2(mx + 14.0, -22.0)]), Color.WHITE)
	if n >= 3:
		_flag(ci, base + Vector2(-14.0, -40.0), 14.0, GOLD)


## Log cabin; a growing stack of logs, a saw blade, then a crane arm.
static func _lumber(ci: CanvasItem, c: Vector2, n: int) -> void:
	var base: Vector2 = c + Vector2(-8.0, 26.0)
	_house(ci, base, 44.0 + 4.0 * float(n), 28.0 + 4.0 * float(n), BODY[BuildingData.LUMBER_CAMP], Color(0.25, 0.5, 0.28))
	for i: int in n + 1:
		var at: Vector2 = base + Vector2(30.0 + float(i % 2) * 6.0, -4.0 - 9.0 * float(i >> 1))
		ci.draw_circle(at, 6.0, PLANK)
		ci.draw_circle(at, 2.5, WOOD.darkened(0.3))
	if n >= 2:
		ci.draw_circle(base + Vector2(-32.0, -6.0), 9.0, STONE)
		ci.draw_circle(base + Vector2(-32.0, -6.0), 3.0, DARK)
	if n >= 3:
		ci.draw_line(base + Vector2(-32.0, 4.0), base + Vector2(-32.0, -30.0), DARK, 3.0)
		ci.draw_rect(Rect2(base + Vector2(-40.0, -34.0), Vector2(22.0, 5.0)), WOOD)
	_window(ci, base + Vector2(-12.0, -16.0))


## Blue cottage on stilts; more hanging fish with level, a boat at level 3.
static func _fishery(ci: CanvasItem, c: Vector2, n: int) -> void:
	var base: Vector2 = c + Vector2(0.0, 18.0)
	for dx: float in [-24.0, -8.0, 8.0, 24.0]:
		ci.draw_line(base + Vector2(dx, 0.0), base + Vector2(dx, 14.0), WOOD, 3.0)
	ci.draw_rect(Rect2(base + Vector2(-34.0, -2.0), Vector2(68.0, 5.0)), PLANK)
	_house(ci, base + Vector2(0.0, -2.0), 44.0 + 6.0 * float(n), 30.0 + 3.0 * float(n), BODY[BuildingData.FISHERY], CREAM.darkened(0.15))
	_window(ci, base + Vector2(-14.0, -18.0))
	for i: int in n:
		var fx: float = -34.0 - 5.0 * float(i)
		ci.draw_line(base + Vector2(fx, -26.0), base + Vector2(fx, -14.0), DARK, 1.0)
		ci.draw_colored_polygon(PackedVector2Array([base + Vector2(fx - 4.0, -10.0),
			base + Vector2(fx + 4.0, -10.0), base + Vector2(fx, -20.0)]), Color(0.75, 0.85, 0.9))
	if n >= 3:
		ci.draw_colored_polygon(PackedVector2Array([base + Vector2(26.0, 12.0), base + Vector2(46.0, 12.0),
			base + Vector2(42.0, 20.0), base + Vector2(30.0, 20.0)]), RED)


## Stone tower (Kenney tile, one per storey) with a lamp; light beams from level 2.
static func _lighthouse(ci: CanvasItem, c: Vector2, n: int, tower: Texture2D) -> void:
	var top_y: float = 24.0 - 30.0 * float(n - 1)
	for i: int in n:
		var at: Vector2 = c + Vector2(0.0, 24.0 - 30.0 * float(i))
		if tower != null:
			var size: Vector2 = tower.get_size() * 0.6
			ci.draw_texture_rect(tower, Rect2(at - size * 0.5, size), false)
		else:
			ci.draw_circle(at, 18.0, STONE)
	var lamp: Vector2 = c + Vector2(0.0, top_y - 24.0)
	ci.draw_rect(Rect2(lamp + Vector2(-9.0, -6.0), Vector2(18.0, 14.0)), DARK)
	ci.draw_rect(Rect2(lamp + Vector2(-6.0, -4.0), Vector2(12.0, 10.0)), GOLD)
	ci.draw_colored_polygon(PackedVector2Array([lamp + Vector2(-11.0, -6.0), lamp + Vector2(11.0, -6.0),
		lamp + Vector2(0.0, -18.0)]), RED)
	if n >= 2:
		for s: float in [-1.0, 1.0]:
			ci.draw_colored_polygon(PackedVector2Array([lamp + Vector2(s * 10.0, 0.0), lamp + Vector2(s * 40.0, -8.0),
				lamp + Vector2(s * 40.0, 8.0)]), Color(1.0, 0.95, 0.5, 0.45))


## Cream house with a map scroll sign; a window at level 2 (max level 2).
static func _map_maker(ci: CanvasItem, c: Vector2, n: int) -> void:
	var base: Vector2 = c + Vector2(0.0, 26.0)
	_house(ci, base, 56.0, 28.0 + 6.0 * float(n), BODY[BuildingData.MAP_MAKER], Color(0.35, 0.4, 0.6))
	var scroll := Rect2(base + Vector2(-18.0, -26.0), Vector2(36.0, 16.0))
	ci.draw_rect(scroll, Color(0.97, 0.93, 0.78))
	ci.draw_rect(scroll, DARK, false, 1.0)
	ci.draw_line(scroll.position + Vector2(5.0, 11.0), scroll.position + Vector2(14.0, 4.0), RED, 2.0)
	ci.draw_line(scroll.position + Vector2(14.0, 4.0), scroll.position + Vector2(30.0, 9.0), RED, 2.0)
	ci.draw_rect(Rect2(scroll.position + Vector2(-3.0, -2.0), Vector2(3.0, 20.0)), WOOD)
	ci.draw_rect(Rect2(scroll.position + Vector2(36.0, -2.0), Vector2(3.0, 20.0)), WOOD)
	if n >= 2:
		_window(ci, base + Vector2(-22.0, -10.0))


## Wide red-roofed inn with a hanging sign and lit windows; chimney at 2, flag and barrels at 3.
static func _tavern(ci: CanvasItem, c: Vector2, n: int) -> void:
	var base: Vector2 = c + Vector2(0.0, 26.0)
	var w: float = 52.0 + 5.0 * float(n)
	_house(ci, base, w, 30.0 + 4.0 * float(n), BODY[BuildingData.TAVERN], RED)
	_window(ci, base + Vector2(-w * 0.3, -18.0))
	_window(ci, base + Vector2(w * 0.3, -18.0))
	ci.draw_line(base + Vector2(w * 0.5, -30.0), base + Vector2(w * 0.5 + 10.0, -30.0), DARK, 2.0)
	ci.draw_circle(base + Vector2(w * 0.5 + 10.0, -24.0), 5.0, GOLD)
	if n >= 2:
		ci.draw_rect(Rect2(base + Vector2(-w * 0.35, -52.0), Vector2(8.0, 14.0)), STONE)
		ci.draw_circle(base + Vector2(-w * 0.35 + 4.0, -58.0), 4.0, Color(0.9, 0.9, 0.9, 0.6))
	if n >= 3:
		_flag(ci, base + Vector2(0.0, -50.0), 14.0, GOLD)
		ci.draw_rect(Rect2(base + Vector2(-w * 0.5 - 12.0, -10.0), Vector2(10.0, 10.0)), WOOD)
