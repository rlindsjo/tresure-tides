class_name Command
extends RefCounted
## Base class of everything that can change a voyage.
## Tagged with the issuing captain and the tick it should apply on.

var captain_id: int = 0
var tick: int = 0


## Command type name used as the "type" key in dictionaries. Subclasses override.
func type() -> String:
	return ""


func to_dict() -> Dictionary:
	var d: Dictionary = {"type": type(), "captain_id": captain_id, "tick": tick}
	_write_fields(d)
	return d


## Subclasses add their own fields to the dictionary here.
func _write_fields(_d: Dictionary) -> void:
	pass


## Subclasses read their own fields from the dictionary here.
## Return false if a field is missing-typed or malformed.
func _read_fields(_d: Dictionary) -> bool:
	return true


## Rebuilds a command from to_dict() output. Returns null (without logging an
## error) when "type" is missing or unknown or a field is malformed, so callers
## can reject bad input. Numbers are converted explicitly (JSON gives floats).
static func from_dict(d: Dictionary) -> Command:
	var cmd: Command = null
	match str(d.get("type", "")):
		"sail_to":
			cmd = SailToCommand.new()
		"claim":
			cmd = ClaimCommand.new()
		"cancel":
			cmd = CancelCommand.new()
		"buy_ship":
			cmd = BuyShipCommand.new()
		"target":
			cmd = TargetCommand.new()
		"work_site":
			cmd = WorkSiteCommand.new()
		_:
			return null
	if not _is_number(d.get("captain_id", 0)) or not _is_number(d.get("tick", 0)):
		return null
	cmd.captain_id = int(d.get("captain_id", 0))
	cmd.tick = int(d.get("tick", 0))
	if not cmd._read_fields(d):
		return null
	return cmd


static func _is_number(v: Variant) -> bool:
	return v is int or v is float
