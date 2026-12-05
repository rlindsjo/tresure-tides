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
func _read_fields(_d: Dictionary) -> void:
	pass


## Rebuilds a command from to_dict() output. Returns null (without logging an
## error) when "type" is missing or unknown, so callers can reject bad input.
static func from_dict(d: Dictionary) -> Command:
	var cmd: Command = null
	match str(d.get("type", "")):
		"sail_to":
			cmd = SailToCommand.new()
		"claim":
			cmd = ClaimCommand.new()
		"cancel":
			cmd = CancelCommand.new()
		_:
			return null
	cmd.captain_id = int(d.get("captain_id", 0))
	cmd.tick = int(d.get("tick", 0))
	cmd._read_fields(d)
	return cmd
