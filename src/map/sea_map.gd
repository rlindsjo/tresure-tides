class_name SeaMap
extends RefCounted
## The voyage map: a tile grid plus the sites placed on it. Data only.
##
## Serialised form: "tiles" is an Array of `height` Strings, one per row, one
## digit per tile (the TileKind.Kind value). Cells are [x, y] arrays.

var width: int = 0
var height: int = 0
var seed: int = 0
var captain_count: int = 0
var tiles: PackedByteArray = PackedByteArray()
## Index = captain slot.
var home_docks: Array[Vector2i] = []
## Per home dock slot: the straight run of water cells from the home island to
## the dock (the dock excluded; empty when the dock touches land).
var home_piers: Array = []
var islands: Array[IslandSite] = []
var wrecks: Array[WreckSite] = []
var treasure_spots: Array[TreasureSite] = []
var beach_crates: Array[BeachCrateSite] = []
## Fish patch points (sea cells).
var crate_points: Array[Vector2i] = []


## A map of the given size, all sea.
static func create(w: int, h: int) -> SeaMap:
	var m := SeaMap.new()
	m.width = w
	m.height = h
	m.tiles.resize(w * h)
	m.tiles.fill(TileKind.Kind.SEA)
	return m


## Map size for a captain count: 3 -> 48x30, 4 -> 64x40. Any other count
## returns Vector2i.ZERO (no such map); callers must treat that as invalid.
static func size_for(captains: int) -> Vector2i:
	match captains:
		3:
			return Vector2i(48, 30)
		4:
			return Vector2i(64, 40)
	return Vector2i.ZERO


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## Out-of-bounds cells read as ROCK (never sailable).
func get_kind(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return TileKind.Kind.ROCK
	return tiles[cell.y * width + cell.x]


## Out-of-bounds writes are ignored.
func set_kind(cell: Vector2i, kind: int) -> void:
	if in_bounds(cell):
		tiles[cell.y * width + cell.x] = kind


func is_sailable(cell: Vector2i) -> bool:
	return in_bounds(cell) and TileKind.is_sailable(tiles[cell.y * width + cell.x])


## The island with this id, or null.
func get_island(island_id: int) -> IslandSite:
	for i: IslandSite in islands:
		if i.id == island_id:
			return i
	return null


func to_dict() -> Dictionary:
	var rows: Array = []
	for y: int in height:
		var row: String = ""
		for x: int in width:
			row += str(tiles[y * width + x])
		rows.append(row)
	var docks: Array = []
	for c: Vector2i in home_docks:
		docks.append([c.x, c.y])
	var piers: Array = []
	for pier: Variant in home_piers:
		var pier_cells: Array = []
		for c: Vector2i in pier:
			pier_cells.append([c.x, c.y])
		piers.append(pier_cells)
	var isl: Array = []
	for i: IslandSite in islands:
		isl.append(i.to_dict())
	var wr: Array = []
	for w: WreckSite in wrecks:
		wr.append(w.to_dict())
	var tr: Array = []
	for t: TreasureSite in treasure_spots:
		tr.append(t.to_dict())
	var beach: Array = []
	for b: BeachCrateSite in beach_crates:
		beach.append(b.to_dict())
	var crates: Array = []
	for c: Vector2i in crate_points:
		crates.append([c.x, c.y])
	return {
		"width": width, "height": height, "seed": str(seed), "captain_count": captain_count,
		"tiles": rows, "home_docks": docks, "home_piers": piers, "islands": isl, "wrecks": wr,
		"treasure_spots": tr, "beach_crates": beach, "crate_points": crates,
	}


## Returns null on malformed input: width or height <= 0, row count != height,
## row length != width, a tile character outside '0'-'3', or a bad cell/site.
static func from_dict(d: Dictionary) -> SeaMap:
	var w: int = int(d.get("width", 0))
	var h: int = int(d.get("height", 0))
	var rows: Variant = d.get("tiles", [])
	if w <= 0 or h <= 0 or typeof(rows) != TYPE_ARRAY or rows.size() != h:
		return null
	var m := SeaMap.create(w, h)
	m.seed = str(d.get("seed", "0")).to_int()
	m.captain_count = int(d.get("captain_count", 0))
	for y: int in h:
		var row: String = str(rows[y])
		if row.length() != w:
			return null
		for x: int in w:
			var kind: int = row.unicode_at(x) - 48
			if kind < 0 or kind > 3:
				return null
			m.tiles[y * w + x] = kind
	for c: Variant in d.get("home_docks", []):
		if not CellCodec.is_cell(c):
			return null
		m.home_docks.append(CellCodec.to_cell(c))
	var piers: Variant = d.get("home_piers", [])
	if typeof(piers) != TYPE_ARRAY:
		return null
	for pier: Variant in piers:
		if typeof(pier) != TYPE_ARRAY:
			return null
		var pier_cells: Array[Vector2i] = []
		for c: Variant in pier:
			if not CellCodec.is_cell(c):
				return null
			pier_cells.append(CellCodec.to_cell(c))
		m.home_piers.append(pier_cells)
	for i: Variant in d.get("islands", []):
		var isl: IslandSite = IslandSite.from_dict(i)
		if isl == null:
			return null
		m.islands.append(isl)
	for wr: Variant in d.get("wrecks", []):
		var wreck: WreckSite = WreckSite.from_dict(wr)
		if wreck == null:
			return null
		m.wrecks.append(wreck)
	for t: Variant in d.get("treasure_spots", []):
		var spot: TreasureSite = TreasureSite.from_dict(t)
		if spot == null:
			return null
		m.treasure_spots.append(spot)
	for b: Variant in d.get("beach_crates", []):
		var crate: BeachCrateSite = BeachCrateSite.from_dict(b)
		if crate == null:
			return null
		m.beach_crates.append(crate)
	for c: Variant in d.get("crate_points", []):
		if not CellCodec.is_cell(c):
			return null
		m.crate_points.append(CellCodec.to_cell(c))
	return m
