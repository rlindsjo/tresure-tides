class_name GameEvent
extends RefCounted
## Something that happened in the simulation, for presentation and logs.
## Event type names are constants on the class that emits them.
## `data` is presentation/log data: after a JSON round trip its numbers may come
## back as floats. Events are never part of state hashes.

var type: String = ""
var tick: int = 0
var data: Dictionary = {}


static func make(event_type: String, event_tick: int, event_data: Dictionary = {}) -> GameEvent:
	var e := GameEvent.new()
	e.type = event_type
	e.tick = event_tick
	e.data = event_data.duplicate(true)
	return e


func to_dict() -> Dictionary:
	return {"type": type, "tick": tick, "data": data.duplicate(true)}


## Returns null when "data" is present but not a Dictionary, or type/tick are not
## of the right kind.
static func from_dict(d: Dictionary) -> GameEvent:
	var data_in: Variant = d.get("data", {})
	if not data_in is Dictionary:
		return null
	if not d.get("type", "") is String or not _is_number(d.get("tick", 0)):
		return null
	return make(String(d.get("type", "")), int(d.get("tick", 0)), data_in)


static func _is_number(v: Variant) -> bool:
	return v is int or v is float
