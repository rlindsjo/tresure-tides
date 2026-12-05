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
var islands: Array[IslandSite] = []
var wrecks: Array[WreckSite] = []
var treasure_spots: Array[TreasureSite] = []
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
	var isl: Array = []
	for i: IslandSite in islands:
		isl.append(i.to_dict())
	var wr: Array = []
	for w: WreckSite in wrecks:
		wr.append(w.to_dict())
	var tr: Array = []
	for t: TreasureSite in treasure_spots:
		tr.append(t.to_dict())
	var crates: Array = []
	for c: Vector2i in crate_points:
		crates.append([c.x, c.y])
	return {
		"width": width, "height": height, "seed": str(seed), "captain_count": captain_count,
		"tiles": rows, "home_docks": docks, "islands": isl, "wrecks": wr,
		"treasure_spots": tr, "crate_points": crates,
	}


static func from_dict(d: Dictionary) -> SeaMap:
	var m := SeaMap.create(int(d.get("width", 0)), int(d.get("height", 0)))
	m.seed = str(d.get("seed", "0")).to_int()
	m.captain_count = int(d.get("captain_count", 0))
	var rows: Array = d.get("tiles", [])
	for y: int in mini(rows.size(), m.height):
		var row: String = str(rows[y])
		for x: int in mini(row.length(), m.width):
			m.tiles[y * m.width + x] = row.unicode_at(x) - 48
	for c: Variant in d.get("home_docks", []):
		m.home_docks.append(Vector2i(int(c[0]), int(c[1])))
	for i: Variant in d.get("islands", []):
		m.islands.append(IslandSite.from_dict(i))
	for w: Variant in d.get("wrecks", []):
		m.wrecks.append(WreckSite.from_dict(w))
	for t: Variant in d.get("treasure_spots", []):
		m.treasure_spots.append(TreasureSite.from_dict(t))
	for c: Variant in d.get("crate_points", []):
		m.crate_points.append(Vector2i(int(c[0]), int(c[1])))
	return m
