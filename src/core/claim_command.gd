class_name ClaimCommand
extends Command
## Order a ship to claim a harbour island.

var island_id: int = 0


func type() -> String:
	return "claim"


func _write_fields(d: Dictionary) -> void:
	d["island_id"] = island_id


func _read_fields(d: Dictionary) -> void:
	island_id = int(d.get("island_id", 0))
