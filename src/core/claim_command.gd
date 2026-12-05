class_name ClaimCommand
extends Command
## Order a ship to claim a harbour island.

var island_id: int = 0


func type() -> String:
	return "claim"


func _write_fields(d: Dictionary) -> void:
	d["island_id"] = island_id


func _read_fields(d: Dictionary) -> bool:
	var v: Variant = d.get("island_id", null)
	if not (v is int or v is float):
		return false
	island_id = int(v)
	return true
