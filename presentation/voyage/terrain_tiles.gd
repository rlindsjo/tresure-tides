class_name TerrainTiles
extends RefCounted
## Pure tile picking: which Kenney tiles (Tiles/tile_NN.png, 64 px) draw a map cell.
## Reads only the cell's kind and its 8 neighbours. Out of bounds reads as sea
## here (SeaMap.get_kind says ROCK there; that is for sailing, not drawing).
##
## Quarter autotiling. Each cell is drawn as four 32 px quarters (NW, NE, SW, SE).
## For the quarter at corner (sx, sy) of a land cell, look at the side neighbours
## H = cell + (sx, 0) and V = cell + (0, sy) and the diagonal D = cell + (sx, sy),
## and take that corner's quadrant of one Kenney tile (a quarter is the tile
## number plus a quadrant qx, qy in 0..1; see quarters_for and atlas_coords).
##
## Kenney tile numbers (sheet is 16 wide: tile N is at column (N-1)%16, row (N-1)/16):
##
##   Sea                    73              plain light blue, on the sea layer under all land
##   Sand island 3x3        1  2  3         outer coast pieces: a quarter with sea on H, V or both
##                          17 -- 19        (18 is not used, see below)
##                          33 34 35
##   Grassy island pieces   6 7/8 9         sand rim with a grass edge on its inner side:
##                          22 -- 25        used for a quarter that faces grass (7/8 and 55/56 and
##                          38 -- 41        22/38 and 25/41 alternate by cell parity; the corner
##                          54 55/56 57     tiles carry a small grass nub, used on the diagonal)
##   Grass in sand corners  36 37 52 53     grass frame with a rounded sand corner: a sand quarter
##                                          whose H and V are both grass
##   Grass interior         23 39 40 (24)   plain grass; 24 has sparkles, 1 cell in 15
##   Sand interior          68 69           plain sand with faint speckles (also fills the concave
##                                          sea corner, see below)
##   Rock (decoration)      65 66 67        grey rock with a little grass, drawn over the grass
##
## Rules for a sand quarter (sea first, then grass):
##   H sea and V sea       outer corner piece of that corner (1 / 3 / 33 / 35)
##   H sea only            west or east edge piece (17 / 19); this also draws thin strips
##   V sea only            north or south edge piece (2 / 34)
##   H and V both grass    36 / 37 / 52 / 53
##   H grass only          22 or 38 (grass to the east), 25 or 41 (grass to the west)
##   V grass only          7 or 8 (grass to the south), 55 or 56 (grass to the north)
##   D grass only          the grassy corner nub: 6 (SE), 54 (NE), 9 (SW), 57 (NW)
##   D sea (H, V land)     the concave sea corner: 21 (NW), 20 (NE), 5 (SW), 4 (SE), whose
##                         corner has a rim-coloured quarter circle that rounds the notch
##   anything else         68 or 69
## A grass or rock cell draws all four quarters from one grass tile.
##
## Considered and not used:
##   18              flat darker sand (the rim colour of the sand block); looks like a
##                   dirty patch when used as a filler, so 68/69 fill instead.
##   4 5 20 21       used, but only for their rim-coloured corner (concave sea corner).
##   36 37 52 53     used, but only for the rare sand quarter with grass on both H and V.
##   10-12 26-28 42-44 58 59 74 75   shallow water edge pieces with a darker blue; they
##                   do not match the plain sea tile 73 and the pack has no inner sea
##                   corners for them either.
##   81-96 and the grey path/bridge tiles   not terrain for this game.
## The pack has no true concave-coast tile; 4/5/20/21 are the closest stand-in.
##
## Variants are picked from the cell coordinates, so the same map always draws the same.

const SEA: int = 73
const SAND_CENTERS: Array[int] = [68, 69]
## 15 entries: the sparkle tile 24 shows in 1 grass cell of 15.
const GRASS_TILES: Array[int] = [23, 39, 40, 23, 40, 39, 23, 40, 39, 23, 40, 39, 23, 40, 24]
const ROCK_TILES: Array[int] = [65, 66, 67]
## Every tile number a quarter can come from.
const QUARTER_TILES: Array[int] = [
	73, 1, 2, 3, 17, 19, 33, 34, 35, 6, 7, 8, 9, 22, 25, 38, 41, 54, 55, 56, 57,
	36, 37, 52, 53, 68, 69, 4, 5, 20, 21, 23, 24, 39, 40, 65, 66, 67,
]
## Quarters that face the sea: the sand block's edges and corners, and the concave corners.
const COAST_TILES: Array[int] = [1, 2, 3, 17, 19, 33, 34, 35, 4, 5, 20, 21]
const SHEET_COLUMNS: int = 16
## Plain sand block, indexed [row][col] (centre unused).
const SAND_PLAIN: Array = [[1, 2, 3], [17, 0, 19], [33, 34, 35]]
## Grassy sand block, [row][col], col/row 0..3 as in the 4x4 pack island (interior unused).
const SAND_GRASSY: Array = [[6, 7, 8, 9], [22, 0, 0, 25], [38, 0, 0, 41], [54, 55, 56, 57]]
## Concave sea corner (H and V land, D sea), by corner NW, NE, SW, SE: the tile whose
## matching corner holds a rim-coloured quarter circle (21 NW, 20 NE, 5 SW, 4 SE).
const CONCAVE_CORNERS: Array[int] = [21, 20, 5, 4]
## Quarter corners in drawing order: NW, NE, SW, SE.
const CORNERS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]


## True for a quarter that touches the sea (outer coast pieces and the concave
## corner pieces). TerrainLayer leaves these empty: CoastLayer draws the coast as one
## smooth outline, because these tiles do not line up with each other.
static func is_coast_tile(tile: int) -> bool:
	return COAST_TILES.has(tile)


## Atlas cell of one 32 px quarter in the tilesheet cut into 32 px cells
## (32 wide, 12 high): tile 1-based row-major, qx and qy are 0 or 1.
static func atlas_coords(tile: int, qx: int, qy: int) -> Vector2i:
	return Vector2i((tile - 1) % SHEET_COLUMNS * 2 + qx, (tile - 1) / SHEET_COLUMNS * 2 + qy)


## The four quarters of a cell in order NW, NE, SW, SE, each as
## Vector3i(tile, qx, qy): take quadrant (qx, qy) of Kenney tile `tile`.
static func quarters_for(map: SeaMap, cell: Vector2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var kind: int = _kind(map, cell)
	for corner: Vector2i in CORNERS:
		var tile: int = SEA
		if kind == TileKind.Kind.SEA:
			tile = SEA
		else:
			tile = _land_quarter(map, cell, corner, kind != TileKind.Kind.SAND)
		out.append(Vector3i(tile, (corner.x + 1) / 2, (corner.y + 1) / 2))
	return out


## Rock sprite to draw over the cell's base quarters, or 0 when the cell has none.
static func decoration_for(map: SeaMap, cell: Vector2i) -> int:
	if _kind(map, cell) != TileKind.Kind.ROCK:
		return 0
	return ROCK_TILES[_hash(cell) % ROCK_TILES.size()]


static func _land_quarter(map: SeaMap, cell: Vector2i, corner: Vector2i, is_grass: bool) -> int:
	var h: Vector2i = cell + Vector2i(corner.x, 0)
	var v: Vector2i = cell + Vector2i(0, corner.y)
	var hs: bool = _is_sea(map, h)
	var vs: bool = _is_sea(map, v)
	if hs and vs:
		return SAND_PLAIN[1 + corner.y][1 + corner.x]
	if hs:
		return SAND_PLAIN[1][1 + corner.x]
	if vs:
		return SAND_PLAIN[1 + corner.y][1]
	if is_grass:
		return GRASS_TILES[_hash(cell) % GRASS_TILES.size()]
	var parity: int = (cell.x + cell.y) % 2
	var hg: bool = _is_grass(map, h)
	var vg: bool = _is_grass(map, v)
	if hg and vg:
		return 36 + (corner.x + 1) / 2 + (corner.y + 1) / 2 * 16
	if hg:
		return SAND_GRASSY[1 + parity][0 if corner.x > 0 else 3]
	if vg:
		return SAND_GRASSY[0 if corner.y > 0 else 3][1 + parity]
	if _is_grass(map, cell + corner):
		return SAND_GRASSY[0 if corner.y > 0 else 3][0 if corner.x > 0 else 3]
	if _is_sea(map, cell + corner):
		return CONCAVE_CORNERS[(corner.x + 1) / 2 + (corner.y + 1)]
	return SAND_CENTERS[_hash(cell) % SAND_CENTERS.size()]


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
