class_name CosmeticCommand
extends HarbourCommand
## Base of the commands that name one cosmetic item (buy, set flag, set sail,
## place statue). Subclasses set type().

var item: String = ""


func _write_fields(d: Dictionary) -> void:
	d["item"] = item


func _read_fields(d: Dictionary) -> bool:
	var v: Variant = d.get("item", null)
	if not v is String:
		return false
	item = v
	return true
