class_name CoastLayer
extends Node2D
## Draws every island's coast as one smooth outline: dark edge, sand rim, light sand.
## It sits under the tile layer, which leaves the coast quarters empty
## (see TerrainTiles.is_coast_tile), so the sand seen at the coast comes from here.

const OUTLINE_COLOR: Color = Color("bba982")
const RIM_COLOR: Color = Color("eeddb9")
const SAND_COLOR: Color = Color("fae8c2")
const GRASS_COLOR: Color = Color("2ecc71")
const GRASS_LIGHT: Color = Color("58dc92")
const GRASS_DARK: Color = Color("27ae60")
const SAND_LIGHT: Color = Color("fff5df")
const SAND_DARK: Color = Color("e5d2aa")
const SHEET: Texture2D = preload("res://assets/kenney_pirate-pack/Tilesheet/tiles_sheet.png")
const SHEET_TILE_PX: int = 64
const OUTLINE_PX: float = 3.0
## Rim depth in pixels (the tiles' rim is about a third of a tile).
const RIM_PX: float = 21.0

var _shapes: Array[PackedVector2Array] = []
var _grass: Array[PackedVector2Array] = []
var _freckles: Array[Dictionary] = []
var _plants: Array[Dictionary] = []


## Builds the outlines for a map. Safe to call again for another map.
func build(map: SeaMap) -> void:
	_shapes.clear()
	_grass.clear()
	_freckles = Freckles.plan(map)
	_plants = GrassPlants.plan(map)
	for loop: PackedVector2Array in CoastShape.grass_loops(map):
		_grass.append(CoastShape.foliage(CoastShape.grass_shape(loop)))
	for loop: PackedVector2Array in CoastShape.loops(map):
		_shapes.append(CoastShape.shape(loop))
	queue_redraw()


func _draw() -> void:
	for shape: PackedVector2Array in _shapes:
		_fill(Geometry2D.offset_polygon(shape, OUTLINE_PX, Geometry2D.JOIN_ROUND), OUTLINE_COLOR)
		_fill([shape] as Array[PackedVector2Array], RIM_COLOR)
		_fill(Geometry2D.offset_polygon(shape, -RIM_PX, Geometry2D.JOIN_ROUND), SAND_COLOR)
	for grass: PackedVector2Array in _grass:
		_fill([grass] as Array[PackedVector2Array], GRASS_COLOR)
	for f: Dictionary in _freckles:
		var p: Vector2 = f["pos"]
		var r: float = f["size"]
		var color: Color
		if f["grass"]:
			color = GRASS_LIGHT if f["light"] else GRASS_DARK
		else:
			color = SAND_LIGHT if f["light"] else SAND_DARK
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0),
				p + Vector2(0, r), p + Vector2(-r, 0)]), color)
	for plant: Dictionary in _plants:
		var index: int = int(plant["tile"]) - 1
		var source := Rect2(Vector2(index % 16, index / 16) * SHEET_TILE_PX, Vector2.ONE * SHEET_TILE_PX)
		var size: Vector2 = Vector2.ONE * float(plant["size"])
		draw_texture_rect_region(SHEET, Rect2((plant["pos"] as Vector2) - size * 0.5, size), source)


func _fill(polygons: Array[PackedVector2Array], color: Color) -> void:
	for poly: PackedVector2Array in polygons:
		if poly.size() >= 3 and not Geometry2D.triangulate_polygon(poly).is_empty():
			draw_colored_polygon(poly, color)
