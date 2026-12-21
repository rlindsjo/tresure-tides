class_name BeachOption
extends RefCounted
## One way to work a loot site: stop the ship on `stop`, row `boat` tiles to the
## shore beside `beach` (a SAND tile) and walk `walk` land tiles from there to
## the site's tile. `trip_ticks` is the full work time of that choice.

var stop: Vector2i = Vector2i.ZERO
var beach: Vector2i = Vector2i.ZERO
var boat: int = 0
var walk: int = 0
var trip_ticks: int = 0


func to_dict() -> Dictionary:
	return {"stop": [stop.x, stop.y], "beach": [beach.x, beach.y], "boat": boat,
		"walk": walk, "trip_ticks": trip_ticks}


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> BeachOption:
	if not CellCodec.is_cell(d.get("stop", null)) or not CellCodec.is_cell(d.get("beach", null)) \
			or not CellCodec.is_count(d.get("boat", null)) \
			or not CellCodec.is_count(d.get("walk", null)) \
			or not CellCodec.is_count(d.get("trip_ticks", null)):
		return null
	var o := BeachOption.new()
	o.stop = CellCodec.to_cell(d["stop"])
	o.beach = CellCodec.to_cell(d["beach"])
	o.boat = int(d["boat"])
	o.walk = int(d["walk"])
	o.trip_ticks = int(d["trip_ticks"])
	return o
