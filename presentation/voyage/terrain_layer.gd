class_name TerrainLayer
extends TileMapLayer
## Draws a SeaMap with the Kenney tilesheet. This node is the land layer; a
## child TileMapLayer under it holds the sea, and another holds rock decorations.
## All three share one TileSet built in code from tiles_sheet.png cut into 32 px quarters (32 x 12 cells).

const SHEET_PATH: String = "res://assets/kenney_pirate-pack/Tilesheet/tiles_sheet.png"
const QUARTER_PX: int = ViewConstants.TILE_PX / 2
const ATLAS_COLUMNS: int = 32
const ATLAS_ROWS: int = 12
const SOURCE_ID: int = 0

var _sea: TileMapLayer
var _decor: TileMapLayer
var _coast: CoastLayer


func _init() -> void:
	z_index = ViewConstants.Z_TERRAIN
	var tile_set: TileSet = _build_tile_set()
	_sea = TileMapLayer.new()
	_sea.name = "Sea"
	_sea.tile_set = tile_set
	_decor = TileMapLayer.new()
	_decor.name = "Decor"
	_decor.tile_set = tile_set
	self.tile_set = tile_set
	add_child(_sea)
	move_child(_sea, 0)
	z_as_relative = true
	_sea.z_index = -1
	_coast = CoastLayer.new()
	_coast.name = "Coast"
	add_child(_coast)
	_coast.z_index = -1
	add_child(_decor)
	_decor.z_index = 1


## Fills all three layers from the map. Safe to call again for another map.
## Each map cell is four 32 px layer cells (its quarters).
func build(map: SeaMap) -> void:
	clear()
	_sea.clear()
	_decor.clear()
	_coast.build(map)
	for y in map.height:
		for x in map.width:
			var cell := Vector2i(x, y)
			var is_sea: bool = map.get_kind(cell) == TileKind.Kind.SEA
			_put_quarters(_sea, cell, _quarters_of(TerrainTiles.SEA))
			if is_sea:
				continue
			_put_quarters(self, cell, TerrainTiles.quarters_for(map, cell))
			var deco: int = TerrainTiles.decoration_for(map, cell)
			if deco > 0:
				_put_quarters(_decor, cell, _quarters_of(deco))


func _put_quarters(layer: TileMapLayer, cell: Vector2i, quarters: Array[Vector3i]) -> void:
	for i in quarters.size():
		var q: Vector3i = quarters[i]
		if layer == self and TerrainTiles.is_coast_tile(q.x):
			continue
		var layer_cell := Vector2i(cell.x * 2 + i % 2, cell.y * 2 + i / 2)
		layer.set_cell(layer_cell, SOURCE_ID, TerrainTiles.atlas_coords(q.x, q.y, q.z))


## All four quadrants of one whole tile, in NW, NE, SW, SE order.
static func _quarters_of(tile: int) -> Array[Vector3i]:
	return [Vector3i(tile, 0, 0), Vector3i(tile, 1, 0), Vector3i(tile, 0, 1), Vector3i(tile, 1, 1)]


static func _build_tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(QUARTER_PX, QUARTER_PX)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(SHEET_PATH)
	atlas.texture_region_size = Vector2i(QUARTER_PX, QUARTER_PX)
	for ty in ATLAS_ROWS:
		for tx in ATLAS_COLUMNS:
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, SOURCE_ID)
	return ts
