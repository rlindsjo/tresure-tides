class_name TerrainTiles
extends RefCounted
## Pure tile picking: which Kenney tile (Tiles/tile_NN.png) draws a map cell.
## Reads only the cell's kind and its 8 neighbours. Out of bounds reads as sea
## here (SeaMap.get_kind says ROCK there; that is for sailing, not drawing).
##
## The pack has no inner (concave) corner tiles and no strip tiles, so those
## shapes fall back to the nearest tile and never leave a hole.
##
## Kenney tile numbers (sheet is 16 wide, tile N is at column (N-1)%16, row (N-1)/16):
##
##   Sea             73                  plain light blue; every cell gets one on the sea layer
##   Sand, plain     1  2  3             NW N NE coast (sea beyond the edge, sand behind)
##                   17 .. 19            W, E coast (centre: 68 69, dotted sand)
##                   33 34 35            SW S SE coast
##   Sand, grassy    6  7/8 9            same shapes, but grass shows behind the sand rim
##                   22 .. 25            (N edge 7 8, S edge 55 56, W edge 22 38,
##                   54 55/56 57          E edge 25 41); used when the cell behind is grass
##   Grass interior  23 24 39 40         plain grass (24 has sparkles, used rarely)
##   Rock (overlay)  65 66 67            grey rock with a little grass, drawn over grass
##
## Shape rules for a land cell (S, E, N, W = orthogonal neighbour is sea):
##   one side sea         -> that edge tile (grassy variant if the cell behind is grass)
##   two adjacent sides   -> outer corner tile
##   neither of an axis   -> centre on that axis (so inner corners, where only a
##                           diagonal is sea, use a plain sand centre tile)
##   both sides of an axis (thin strip) -> centre on that axis
##   all four sides sea (single tile) -> plain sand centre
## Variants (7 vs 8, 68 vs 69, ...) are picked from the cell coordinates, so the
## same map always draws the same.

const SEA: int = 73
const SAND_CENTERS: Array[int] = [68, 69]
const GRASS_TILES: Array[int] = [23, 39, 40, 23, 40, 39, 24]
const ROCK_TILES: Array[int] = [65, 66, 67]

## Plain sand block, indexed [row][col].
const SAND_PLAIN: Array = [[1, 2, 3], [17, 0, 19], [33, 34, 35]]
## Grassy sand block, [row][col], col/row 0..3 as in the 4x4 pack island; the
## two middle edge variants are alternated by cell parity.
const SAND_GRASSY: Array = [[6, 7, 8, 9], [22, 0, 0, 25], [38, 0, 0, 41], [54, 55, 56, 57]]


## Tile for the land/sea base layer.
static func tile_for(map: SeaMap, cell: Vector2i) -> int:
	var kind: int = _kind(map, cell)
	match kind:
		TileKind.Kind.SEA:
			return SEA
		TileKind.Kind.SAND:
			return _land_tile(map, cell, false)
		_:
			return _land_tile(map, cell, true)


## Rock sprite to draw over the base tile, or 0 when the cell has none.
static func decoration_for(map: SeaMap, cell: Vector2i) -> int:
	if _kind(map, cell) != TileKind.Kind.ROCK:
		return 0
	return ROCK_TILES[_hash(cell) % ROCK_TILES.size()]


static func _land_tile(map: SeaMap, cell: Vector2i, grassy_self: bool) -> int:
	var n: bool = _is_sea(map, cell + Vector2i.UP)
	var s: bool = _is_sea(map, cell + Vector2i.DOWN)
	var w: bool = _is_sea(map, cell + Vector2i.LEFT)
	var e: bool = _is_sea(map, cell + Vector2i.RIGHT)
	var col: int = 1
	if w != e:
		col = 0 if w else 2
	var row: int = 1
	if n != s:
		row = 0 if n else 2
	if col == 1 and row == 1:
		return _interior(map, cell, grassy_self)
	# Which side the land continues towards (opposite the sea).
	var dx: int = 0 if col == 1 else (1 if col == 0 else -1)
	var dy: int = 0 if row == 1 else (1 if row == 0 else -1)
	var behind_grass: bool = grassy_self or _is_grass(map, cell + Vector2i(dx, dy))
	if not behind_grass:
		return SAND_PLAIN[row][col]
	return _grassy(col, row, cell)


## Cell with no sea on an axis-defining side: land centre (grass or sand).
static func _interior(map: SeaMap, cell: Vector2i, grassy_self: bool) -> int:
	if grassy_self:
		return GRASS_TILES[_hash(cell) % GRASS_TILES.size()]
	return SAND_CENTERS[_hash(cell) % SAND_CENTERS.size()]


static func _grassy(col: int, row: int, cell: Vector2i) -> int:
	# Map 0..2 to the 4-wide pack block: the middle position alternates 1 / 2.
	var parity: int = (cell.x + cell.y) % 2
	var c: int = 1 + parity if col == 1 else col * 3 / 2
	var r: int = 1 + parity if row == 1 else row * 3 / 2
	return SAND_GRASSY[r][c]


static func _kind(map: SeaMap, cell: Vector2i) -> int:
	if not map.in_bounds(cell):
		return TileKind.Kind.SEA
	return map.get_kind(cell)


static func _is_sea(map: SeaMap, cell: Vector2i) -> bool:
	return _kind(map, cell) == TileKind.Kind.SEA


static func _is_grass(map: SeaMap, cell: Vector2i) -> bool:
	var k: int = _kind(map, cell)
	return k == TileKind.Kind.GRASS or k == TileKind.Kind.ROCK


static func _hash(cell: Vector2i) -> int:
	return absi(cell.x * 73856093 ^ cell.y * 19349663) % 1000003
