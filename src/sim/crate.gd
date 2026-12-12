class_name Crate
extends RefCounted
## Loot that respawns: a fish patch at sea (kind "fish", `landing == tile`,
## taken by sailing over it) or a wood crate on a beach (kind "wood",
## `landing` is the sea cell beside it, fetched by a stopped ship). The kind is
## fixed per source. `respawn_at` is the tick at which it reappears after
## being collected, or -1 while it is present.

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
var landing: Vector2i = Vector2i.ZERO
var kind: String = "wood"
var respawn_at: int = -1
## Wood only: the sand tile the crew lands on, the land steps from it to `tile`
## and the boat steps from the stop cell (`landing`) to the shore (M2d).
## Fish: `beach == tile`, 0, 0.
var beach: Vector2i = Vector2i.ZERO
var walk_tiles: int = 0
var boat_tiles: int = 0


func is_beach() -> bool:
	return landing != tile


func is_present() -> bool:
	return respawn_at < 0


func to_dict() -> Dictionary:
	return {"id": id, "tile": [tile.x, tile.y], "landing": [landing.x, landing.y],
		"kind": kind, "respawn_at": respawn_at, "beach": [beach.x, beach.y],
		"walk_tiles": walk_tiles, "boat_tiles": boat_tiles}


## Returns null on any malformed field, or a kind that does not match its
## source (fish lie at sea, landing == tile; wood lies on a beach, landing != tile).
static func from_dict(d: Dictionary) -> Crate:
	if not SimDict.has_num(d, "id") or not SimDict.has_num(d, "respawn_at"):
		return null
	if not CellCodec.is_cell(d.get("tile", null)) or not CellCodec.is_cell(d.get("landing", null)) \
			or not CellCodec.is_cell(d.get("beach", null)) \
			or not CellCodec.is_count(d.get("walk_tiles", null)) \
			or not CellCodec.is_count(d.get("boat_tiles", null)):
		return null
	var walk: int = int(d["walk_tiles"])
	var boat: int = int(d["boat_tiles"])
	if boat > MapRules.MAX_BOAT_TILES or walk > MapRules.CRATE_MAX_WALK:
		return null
	var k: Variant = d.get("kind", null)
	if not k is String or not Cargo.KINDS.has(k):
		return null
	var tile: Vector2i = CellCodec.to_cell(d["tile"])
	var landing: Vector2i = CellCodec.to_cell(d["landing"])
	if (k == "fish") != (landing == tile):
		return null
	if k == "wood" and boat < 1:
		return null
	var c := Crate.new()
	c.id = int(d["id"])
	c.tile = tile
	c.landing = landing
	c.kind = k
	c.respawn_at = int(d["respawn_at"])
	c.beach = CellCodec.to_cell(d["beach"])
	c.walk_tiles = walk
	c.boat_tiles = boat
	return c
