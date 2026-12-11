class_name PlaceStatueCommand
extends CosmeticCommand
## Places an owned statue on a decoration plot (7 or 8).

var plot: int = 0


static func make(item_id: String, plot_id: int, time: int) -> PlaceStatueCommand:
	var c := PlaceStatueCommand.new()
	c.item = item_id
	c.plot = plot_id
	c.now = time
	return c


func type() -> String:
	return "place_statue"


func _write_fields(d: Dictionary) -> void:
	super._write_fields(d)
	d["plot"] = plot


func _read_fields(d: Dictionary) -> bool:
	var p: Variant = d.get("plot", null)
	if not super._read_fields(d) or not HarbourDict.is_int(p):
		return false
	plot = int(p)
	return true
