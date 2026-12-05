class_name TerrainLayer
extends TileMapLayer
## Draws a SeaMap with the Kenney tilesheet. This node is the land layer; a
## child TileMapLayer under it holds the sea, and another holds rock decorations.
## All three share one TileSet built in code from tiles_sheet.png (16 x 6 tiles).

const SHEET_PATH: String = "res://assets/kenney_pirate-pack/Tilesheet/tiles_sheet.png"
const SHEET_COLUMNS: int = 16
const SHEET_ROWS: int = 6
const SOURCE_ID: int = 0

var _sea: TileMapLayer
var _decor: TileMapLayer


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
	add_child(_decor)
	_decor.z_index = 1


## Fills all three layers from the map. Safe to call again for another map.
func build(map: SeaMap) -> void:
	clear()
	_sea.clear()
	_decor.clear()
	for y in map.height:
		for x in map.width:
			var cell := Vector2i(x, y)
			var tile: int = TerrainTiles.tile_for(map, cell)
			if tile == TerrainTiles.SEA:
				_sea.set_cell(cell, SOURCE_ID, _atlas_coords(tile))
				continue
			_sea.set_cell(cell, SOURCE_ID, _atlas_coords(TerrainTiles.SEA))
			set_cell(cell, SOURCE_ID, _atlas_coords(tile))
			var deco: int = TerrainTiles.decoration_for(map, cell)
			if deco > 0:
				_decor.set_cell(cell, SOURCE_ID, _atlas_coords(deco))


## Atlas coordinates of Kenney tile number N (1-based, row-major).
static func _atlas_coords(tile: int) -> Vector2i:
	return Vector2i((tile - 1) % SHEET_COLUMNS, (tile - 1) / SHEET_COLUMNS)


static func _build_tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(ViewConstants.TILE_PX, ViewConstants.TILE_PX)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(SHEET_PATH)
	atlas.texture_region_size = Vector2i(ViewConstants.TILE_PX, ViewConstants.TILE_PX)
	for ty in SHEET_ROWS:
		for tx in SHEET_COLUMNS:
			atlas.create_tile(Vector2i(tx, ty))
	ts.add_source(atlas, SOURCE_ID)
	return ts
