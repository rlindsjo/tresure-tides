class_name CollectCommand
extends HarbourCommand
## Moves a producer's stored units into the stock.

var building: String = ""


static func make(building_id: String, time: int) -> CollectCommand:
	var c := CollectCommand.new()
	c.building = building_id
	c.now = time
	return c


func type() -> String:
	return "collect"


func _write_fields(d: Dictionary) -> void:
	d["building"] = building


func _read_fields(d: Dictionary) -> bool:
	var b: Variant = d.get("building", null)
	if not b is String:
		return false
	building = b
	return true
