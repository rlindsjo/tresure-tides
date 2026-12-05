class_name GameEvent
extends RefCounted
## Something that happened in the simulation, for presentation and logs.
## Event type names are constants on the class that emits them.

var type: String = ""
var tick: int = 0
var data: Dictionary = {}


static func make(event_type: String, event_tick: int, event_data: Dictionary = {}) -> GameEvent:
	var e := GameEvent.new()
	e.type = event_type
	e.tick = event_tick
	e.data = event_data
	return e


func to_dict() -> Dictionary:
	return {"type": type, "tick": tick, "data": data.duplicate(true)}


static func from_dict(d: Dictionary) -> GameEvent:
	var data_in: Dictionary = d.get("data", {})
	return make(str(d.get("type", "")), int(d.get("tick", 0)), data_in.duplicate(true))
