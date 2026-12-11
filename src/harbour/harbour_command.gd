class_name HarbourCommand
extends RefCounted
## Base class of serialisable harbour commands. `now` (whole Unix seconds) is
## supplied by the caller; rules use max(now, last_seen).

var now: int = 0


## Command type name used as the "type" key in dictionaries. Subclasses override.
func type() -> String:
	return ""


func to_dict() -> Dictionary:
	var d: Dictionary = {"type": type(), "now": now}
	_write_fields(d)
	return d


## Subclasses add their own fields here.
func _write_fields(_d: Dictionary) -> void:
	pass


## Subclasses read their own fields here; false when a field is malformed.
func _read_fields(_d: Dictionary) -> bool:
	return true


## Rebuilds a command from to_dict() output; null when the type is unknown or a
## field is missing or malformed.
static func from_dict(d: Dictionary) -> HarbourCommand:
	var cmd: HarbourCommand = null
	match str(d.get("type", "")):
		"build":
			cmd = BuildCommand.new()
		"collect":
			cmd = CollectCommand.new()
		"buy_cosmetic":
			cmd = BuyCosmeticCommand.new()
		"set_flag":
			cmd = SetFlagCommand.new()
		"set_sail":
			cmd = SetSailCommand.new()
		"place_statue":
			cmd = PlaceStatueCommand.new()
		_:
			return null
	if not HarbourDict.has_int_in(d, "now", 0, int(HarbourDict.MAX_EXACT)):
		return null
	cmd.now = int(d["now"])
	if not cmd._read_fields(d):
		return null
	return cmd
