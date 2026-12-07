class_name PaintBall
extends RefCounted
## A paint ball in flight (spec M3 T3). It travels from `from` to `to` (aimed at
## the target's position at fire time) and resolves on `arrive_tick`.

var id: int = 0
var shooter_ship_id: int = 0
var shooter_captain_id: int = 0
## "ship" or "merchant", and that target's id.
var target_kind: String = TargetCommand.KIND_SHIP
var target_id: int = 0
var from: Vector2 = Vector2.ZERO
var to: Vector2 = Vector2.ZERO
var fire_tick: int = 0
var arrive_tick: int = 0


func to_dict() -> Dictionary:
	return {
		"id": id, "shooter_ship_id": shooter_ship_id, "shooter_captain_id": shooter_captain_id,
		"target_kind": target_kind, "target_id": target_id,
		"from": [from.x, from.y], "to": [to.x, to.y],
		"fire_tick": fire_tick, "arrive_tick": arrive_tick,
	}


## Returns null on any malformed or out-of-range field.
static func from_dict(d: Dictionary) -> PaintBall:
	for key: String in ["id", "shooter_ship_id", "shooter_captain_id", "target_id",
			"fire_tick", "arrive_tick"]:
		if not SimDict.has_num(d, key):
			return null
	var kind: Variant = d.get("target_kind", null)
	if not kind is String or (kind != TargetCommand.KIND_SHIP and kind != TargetCommand.KIND_MERCHANT):
		return null
	var from_in: Variant = SimDict.to_vec2(d.get("from", null))
	var to_in: Variant = SimDict.to_vec2(d.get("to", null))
	if from_in == null or to_in == null:
		return null
	var b := PaintBall.new()
	b.id = int(d["id"])
	b.shooter_ship_id = int(d["shooter_ship_id"])
	b.shooter_captain_id = int(d["shooter_captain_id"])
	b.target_kind = kind
	b.target_id = int(d["target_id"])
	b.from = from_in
	b.to = to_in
	b.fire_tick = int(d["fire_tick"])
	b.arrive_tick = int(d["arrive_tick"])
	if b.id < 1 or b.fire_tick < 0 or b.arrive_tick <= b.fire_tick:
		return null
	return b
