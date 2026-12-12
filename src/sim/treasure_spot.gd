class_name TreasureSpot
extends RefCounted
## A buried treasure, `dug` from the time someone takes it until it respawns
## (TreasureRespawn). Created from a TreasureSite.
## `access` is the landing cell (sea) a ship stops on, `beach` the sand tile
## the crew lands on, `walk_tiles` the land path length from `beach` to `tile`.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var access: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var walk_tiles: int = 0
## Boat steps from `access` to the shore (M2d).
var boat_tiles: int = 0
var dug: bool = false
## Tick a dug spot comes back; -1 while not dug.
var respawn_at: int = -1


static func from_site(site: TreasureSite) -> TreasureSpot:
	var t := TreasureSpot.new()
	t.id = site.id
	t.tile = site.tile
	t.access = site.access
	t.beach = site.beach
	t.walk_tiles = site.walk_tiles
	t.boat_tiles = site.boat_tiles
	return t


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "access": [access.x, access.y],
		"beach": [beach.x, beach.y], "walk_tiles": walk_tiles,
		"boat_tiles": boat_tiles, "dug": dug,
		"respawn_at": respawn_at}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> TreasureSpot:
	if not SimDict.has_num(d, "id") or not SimDict.has_num(d, "walk_tiles") \
			or not d.get("dug", null) is bool or not SimDict.has_num(d, "respawn_at"):
		return null
	var respawn: float = float(d["respawn_at"])
	# Dug exactly when a respawn tick is set; -1 is the only other value.
	if respawn != floorf(respawn) or respawn < -1.0 or d["dug"] != (respawn >= 0.0):
		return null
	for key: String in ["tile", "access", "beach"]:
		if not CellCodec.is_cell(d.get(key, null)):
			return null
	if not CellCodec.is_count(d.get("boat_tiles", null)) \
			or int(d["boat_tiles"]) > MapRules.MAX_BOAT_TILES:
		return null
	if int(d["walk_tiles"]) < 0:
		return null
	var t := TreasureSpot.new()
	t.id = int(d["id"])
	t.tile = CellCodec.to_cell(d["tile"])
	t.access = CellCodec.to_cell(d["access"])
	t.beach = CellCodec.to_cell(d["beach"])
	t.walk_tiles = int(d["walk_tiles"])
	t.boat_tiles = int(d["boat_tiles"])
	t.dug = d["dug"]
	t.respawn_at = int(respawn)
	return t
