class_name ValidMapBuilder
extends RefCounted
## Builds a full-size 4-captain SeaMap that passes MapValidator. The layout is
## drawn in the top-left quadrant and mirrored into the other three, so every
## home dock sees the same distances and fairness holds exactly.
## Quadrant order matches home dock slots: 0 top-left, 1 top-right,
## 2 bottom-right, 3 bottom-left.

const WIDTH: int = 64
const HEIGHT: int = 40


static func build() -> SeaMap:
	var m: SeaMap = SeaMap.create(WIDTH, HEIGHT)
	m.captain_count = 4
	for q: int in 4:
		m.home_docks.append(_mirror(Vector2i(1, 1), q))
	for q: int in 4:
		# Harbour island, dock on its west side.
		_add_island(m, q * 3, [Vector2i(10, 5), Vector2i(11, 5)], true, Vector2i(9, 5), q)
		_add_island(m, q * 3 + 1, [Vector2i(20, 12)], true, Vector2i(20, 11), q)
		_add_island(m, q * 3 + 2, [Vector2i(14, 15), Vector2i(15, 15)], false, Vector2i.ZERO, q)
		for k: int in 2:
			var w := WreckSite.new()
			w.id = q * 2 + k
			w.tile = _mirror([Vector2i(6, 10), Vector2i(24, 6)][k], q)
			w.map_piece = w.id < 3
			m.wrecks.append(w)
		var t := TreasureSite.new()
		t.id = q
		t.tile = _mirror(Vector2i(30, 3), q)
		t.access = _mirror(Vector2i(29, 3), q)
		m.set_kind(t.tile, TileKind.Kind.SAND)
		m.treasure_spots.append(t)
		for c: Vector2i in [Vector2i(4, 8), Vector2i(16, 2), Vector2i(28, 16), Vector2i(12, 18)]:
			m.crate_points.append(_mirror(c, q))
	return m


static func _mirror(c: Vector2i, quadrant: int) -> Vector2i:
	var x: int = c.x
	var y: int = c.y
	if quadrant == 1 or quadrant == 2:
		x = WIDTH - 1 - x
	if quadrant == 2 or quadrant == 3:
		y = HEIGHT - 1 - y
	return Vector2i(x, y)


static func _add_island(m: SeaMap, id: int, cells: Array[Vector2i], harbour: bool, dock: Vector2i, q: int) -> void:
	var isl := IslandSite.new()
	isl.id = id
	isl.harbour = harbour
	isl.dock = _mirror(dock, q)
	for c: Vector2i in cells:
		var cell: Vector2i = _mirror(c, q)
		isl.tiles.append(cell)
		m.set_kind(cell, TileKind.Kind.SAND)
	m.islands.append(isl)
