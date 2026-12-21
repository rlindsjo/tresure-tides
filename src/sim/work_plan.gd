class_name WorkPlan
extends RefCounted
## A ship's plan for one work order (M2e): which site, the stop cell it works
## from, the beach the boat lands on and the real boat and walk lengths. Fixed
## when the order is given; the simulation never re-plans it.

var site_kind: String = WorkSiteCommand.KIND_WRECK
var site_id: int = -1
var stop: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var boat_tiles: int = 0
var walk_tiles: int = 0


func to_dict() -> Dictionary:
	return {"site_kind": site_kind, "site_id": site_id, "stop": [stop.x, stop.y],
		"beach": [beach.x, beach.y], "boat_tiles": boat_tiles, "walk_tiles": walk_tiles}


func is_site(kind: String, id: int) -> bool:
	return site_kind == kind and site_id == id


## Returns null on any malformed field: an unknown site kind, boat_tiles outside
## 1..MAX_BOAT_TILES, a negative walk, or a negative cell.
static func from_dict(d: Variant) -> WorkPlan:
	if not d is Dictionary:
		return null
	var id: Variant = d.get("site_id", null)
	if not (id is int or (id is float and id == floorf(id))) \
			or not d.get("site_kind", null) is String \
			or not WorkSiteCommand.KINDS.has(d["site_kind"]) \
			or not CellCodec.is_cell(d.get("stop", null)) \
			or not CellCodec.is_cell(d.get("beach", null)) \
			or not CellCodec.is_count(d.get("boat_tiles", null)) \
			or not CellCodec.is_count(d.get("walk_tiles", null)):
		return null
	var p := WorkPlan.new()
	p.site_kind = d["site_kind"]
	p.site_id = int(d["site_id"])
	p.stop = CellCodec.to_cell(d["stop"])
	p.beach = CellCodec.to_cell(d["beach"])
	p.boat_tiles = int(d["boat_tiles"])
	p.walk_tiles = int(d["walk_tiles"])
	if p.boat_tiles < 1 or p.boat_tiles > MapRules.MAX_BOAT_TILES \
			or p.stop.x < 0 or p.stop.y < 0 or p.beach.x < 0 or p.beach.y < 0:
		return null
	return p
