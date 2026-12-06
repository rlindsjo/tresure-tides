class_name CoastLayer
extends Node2D
## Draws every island's coast as one smooth outline: dark edge, sand rim, light sand.
## It sits under the tile layer, which leaves the coast quarters empty
## (see TerrainTiles.is_coast_tile), so the sand seen at the coast comes from here.

const OUTLINE_COLOR: Color = Color("bba982")
const RIM_COLOR: Color = Color("eeddb9")
const SAND_COLOR: Color = Color("fae8c2")
const OUTLINE_PX: float = 3.0
## Rim depth in pixels (the tiles' rim is about a third of a tile).
const RIM_PX: float = 21.0

var _shapes: Array[PackedVector2Array] = []


## Builds the outlines for a map. Safe to call again for another map.
func build(map: SeaMap) -> void:
	_shapes.clear()
	for loop: PackedVector2Array in CoastShape.loops(map):
		_shapes.append(CoastShape.shape(loop))
	queue_redraw()


func _draw() -> void:
	for shape: PackedVector2Array in _shapes:
		_fill(Geometry2D.offset_polygon(shape, OUTLINE_PX, Geometry2D.JOIN_ROUND), OUTLINE_COLOR)
		_fill([shape] as Array[PackedVector2Array], RIM_COLOR)
		_fill(Geometry2D.offset_polygon(shape, -RIM_PX, Geometry2D.JOIN_ROUND), SAND_COLOR)


func _fill(polygons: Array[PackedVector2Array], color: Color) -> void:
	for poly: PackedVector2Array in polygons:
		if poly.size() >= 3 and not Geometry2D.triangulate_polygon(poly).is_empty():
			draw_colored_polygon(poly, color)
