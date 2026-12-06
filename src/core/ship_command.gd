class_name ShipCommand
extends Command
## A command that orders one particular ship of the issuing captain.

var ship_id: int = 0


func _write_fields(d: Dictionary) -> void:
	d["ship_id"] = ship_id
	_write_order_fields(d)


func _read_fields(d: Dictionary) -> bool:
	var v: Variant = d.get("ship_id", null)
	if not _is_number(v):
		return false
	ship_id = int(v)
	return _read_order_fields(d)


## Subclasses add their own fields here.
func _write_order_fields(_d: Dictionary) -> void:
	pass


## Subclasses read their own fields here; false if malformed.
func _read_order_fields(_d: Dictionary) -> bool:
	return true
