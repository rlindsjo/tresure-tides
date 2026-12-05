class_name SailToCommand
extends Command
## Order a ship to sail to a sea tile.

var target: Vector2i = Vector2i.ZERO


func type() -> String:
	return "sail_to"


func _write_fields(d: Dictionary) -> void:
	d["target"] = [target.x, target.y]


func _read_fields(d: Dictionary) -> void:
	var t: Array = d.get("target", [0, 0])
	target = Vector2i(int(t[0]), int(t[1]))
