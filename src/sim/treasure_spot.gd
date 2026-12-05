class_name TreasureSpot
extends RefCounted
## A buried treasure; `dug` once someone has taken it. Created from a TreasureSite.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var access: Vector2i = Vector2i.ZERO
var dug: bool = false


static func from_site(site: TreasureSite) -> TreasureSpot:
	var t := TreasureSpot.new()
	t.id = site.id
	t.tile = site.tile
	t.access = site.access
	return t


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "access": [access.x, access.y], "dug": dug}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> TreasureSpot:
	if not SimDict.has_num(d, "id") or not d.get("dug", null) is bool:
		return null
	if not CellCodec.is_cell(d.get("tile", null)) or not CellCodec.is_cell(d.get("access", null)):
		return null
	var t := TreasureSpot.new()
	t.id = int(d["id"])
	t.tile = CellCodec.to_cell(d["tile"])
	t.access = CellCodec.to_cell(d["access"])
	t.dug = d["dug"]
	return t
