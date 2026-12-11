class_name BuildCommand
extends HarbourCommand
## Build a building or upgrade it one level. `plot` is used only for a first build.

var building: String = ""
var plot: int = 0


static func make(building_id: String, plot_id: int, time: int) -> BuildCommand:
	var c := BuildCommand.new()
	c.building = building_id
	c.plot = plot_id
	c.now = time
	return c


func type() -> String:
	return "build"


func _write_fields(d: Dictionary) -> void:
	d["building"] = building
	d["plot"] = plot


func _read_fields(d: Dictionary) -> bool:
	var b: Variant = d.get("building", null)
	var p: Variant = d.get("plot", null)
	if not b is String or not HarbourDict.is_int(p):
		return false
	building = b
	plot = int(p)
	return true
