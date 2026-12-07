class_name TargetCommand
extends ShipCommand
## Set the ship's target: a rival ship or a merchant. It only sets the target;
## it does not steer. `aim_offset` moves the aim point (players send zero, the
## AI sends its aiming error); the sim applies it blindly.

const KIND_SHIP: String = "ship"
const KIND_MERCHANT: String = "merchant"

var target_kind: String = KIND_SHIP
var target_id: int = 0
var aim_offset: Vector2 = Vector2.ZERO


func type() -> String:
	return "target"


func _write_order_fields(d: Dictionary) -> void:
	d["target_kind"] = target_kind
	d["target_id"] = target_id
	d["aim_offset"] = [aim_offset.x, aim_offset.y]


func _read_order_fields(d: Dictionary) -> bool:
	var kind: Variant = d.get("target_kind", null)
	if not kind is String or (kind != KIND_SHIP and kind != KIND_MERCHANT):
		return false
	var id: Variant = d.get("target_id", null)
	if not _is_number(id):
		return false
	var offset := Vector2.ZERO
	if d.has("aim_offset"):
		var a: Variant = d["aim_offset"]
		if not a is Array or a.size() != 2 or not _is_number(a[0]) or not _is_number(a[1]):
			return false
		offset = Vector2(float(a[0]), float(a[1]))
		if not is_finite(offset.x) or not is_finite(offset.y) \
				or offset.length() > SimConstants.MAX_AIM_OFFSET_TILES:
			return false
	target_kind = kind
	target_id = int(id)
	aim_offset = offset
	return true
