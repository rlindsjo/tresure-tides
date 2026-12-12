class_name Captain
extends RefCounted
## One captain: identity, home, banked wealth, fog of war and known treasure.

var id: int = 0
var slot: int = 0
var home_dock: Vector2i = Vector2i.ZERO
var banked_gold: int = 0
var banked_wood: int = 0
var banked_fish: int = 0
## One byte per map tile (row-major), 1 = revealed.
var fog: PackedByteArray = PackedByteArray()
var known_treasure: Array[int] = []


func banked_dict() -> Dictionary:
	return {"gold": banked_gold, "wood": banked_wood, "fish": banked_fish}


func to_dict() -> Dictionary:
	var known: Array = []
	for t: int in known_treasure:
		known.append(t)
	return {
		"id": id, "slot": slot, "home_dock": [home_dock.x, home_dock.y],
		"banked": banked_dict(),
		"fog": Marshalls.raw_to_base64(fog), "fog_size": fog.size(),
		"known_treasure": known,
	}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> Captain:
	for key: String in ["id", "slot", "fog_size"]:
		if not SimDict.has_num(d, key):
			return null
	if not CellCodec.is_cell(d.get("home_dock", null)):
		return null
	var banked: Variant = d.get("banked", null)
	if not banked is Dictionary:
		return null
	for key: String in ["gold", "wood", "fish"]:
		if not SimDict.has_num(banked, key):
			return null
	if not d.get("fog", null) is String or not d.get("known_treasure", null) is Array:
		return null
	var c := Captain.new()
	c.id = int(d["id"])
	c.slot = int(d["slot"])
	c.home_dock = CellCodec.to_cell(d["home_dock"])
	c.banked_gold = int(banked["gold"])
	c.banked_wood = int(banked["wood"])
	c.banked_fish = int(banked["fish"])
	c.fog = Marshalls.base64_to_raw(d["fog"])
	if c.fog.size() != int(d["fog_size"]):
		return null
	for t: Variant in d["known_treasure"]:
		# Duplicates would survive the single erase on respawn (TreasureRespawn).
		if not SimDict.is_num(t) or c.known_treasure.has(int(t)):
			return null
		c.known_treasure.append(int(t))
	return c
