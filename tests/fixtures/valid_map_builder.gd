class_name ValidMapBuilder
extends RefCounted
## Builds a full-size 4-captain SeaMap that passes MapValidator. The layout is
## drawn in the top-left quadrant and mirrored into the other three, so every
## home dock sees the same distances and fairness holds exactly.
## Quadrant order matches home dock slots: 0 top-left, 1 top-right,
## 2 bottom-right, 3 bottom-left.

const WIDTH: int = 64
const HEIGHT: int = 40
## Quadrant-0 stop cells (open sea, one boat step from the shore cell beside the beach tile).
## Wreck 0's beach tile lies two south of its stop cell, wreck
## 1's two east of it; beach crates lie two south of theirs.
const WRECK_LANDINGS: Array[Vector2i] = [Vector2i(6, 9), Vector2i(23, 6)]
const CRATE_LANDINGS: Array[Vector2i] = [Vector2i(16, 1), Vector2i(28, 15)]
const FISH_POINTS: Array[Vector2i] = [Vector2i(4, 8), Vector2i(12, 18)]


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
			w.landing = _mirror(WRECK_LANDINGS[k], q)
			w.tile = _mirror(WRECK_LANDINGS[k] + Vector2i(0, 2) if k == 0 else WRECK_LANDINGS[k] + Vector2i(2, 0), q)
			w.boat_tiles = 1
			w.map_piece = w.id < 3
			m.wrecks.append(w)
		# Treasure: stop cell (28,3), beach (30,3), buried 2 steps inland at (30,5).
		var t := TreasureSite.new()
		t.id = q
		t.tile = _mirror(Vector2i(30, 5), q)
		t.access = _mirror(Vector2i(28, 3), q)
		t.boat_tiles = 1
		t.beach = _mirror(Vector2i(30, 3), q)
		t.walk_tiles = 2
		m.treasure_spots.append(t)
		for k: int in 2:
			var b := BeachCrateSite.new()
			b.id = q * 2 + k
			b.landing = _mirror(CRATE_LANDINGS[k], q)
			b.tile = _mirror(CRATE_LANDINGS[k] + Vector2i(0, 2), q)
			b.beach = b.tile
			b.walk_tiles = 0
			b.boat_tiles = 1
			m.beach_crates.append(b)
		for c: Vector2i in FISH_POINTS:
			m.crate_points.append(_mirror(c, q))
	# One island per quadrant carries every beach tile (scattered, one island
	# for the fixture's sake); ids follow the harbour and plain islands.
	for q: int in 4:
		var isl := IslandSite.new()
		isl.id = 12 + q
		for c: Vector2i in [Vector2i(6, 11), Vector2i(25, 6), Vector2i(16, 3), Vector2i(28, 17),
				Vector2i(30, 3), Vector2i(30, 4), Vector2i(30, 5)]:
			var cell: Vector2i = _mirror(c, q)
			isl.tiles.append(cell)
			m.set_kind(cell, TileKind.Kind.GRASS if c.y >= 4 and c.x == 30 else TileKind.Kind.SAND)
		m.islands.append(isl)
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
