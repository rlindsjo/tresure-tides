class_name SailToCommand
extends ShipCommand
## Order a ship to sail to a sea tile.

var target: Vector2i = Vector2i.ZERO


func type() -> String:
	return "sail_to"


func _write_order_fields(d: Dictionary) -> void:
	d["target"] = [target.x, target.y]


func _read_order_fields(d: Dictionary) -> bool:
	var t: Variant = d.get("target", null)
	if not t is Array or t.size() != 2:
		return false
	for n: Variant in t:
		if not (n is int or n is float):
			return false
	target = Vector2i(int(t[0]), int(t[1]))
	return true
