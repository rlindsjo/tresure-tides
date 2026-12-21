class_name WorkSiteCommand
extends ShipCommand
## Order a ship to work a loot site (wreck, wood crate or treasure spot): it
## stops at a beaching cell chosen by the simulation and works from there.

const KIND_WRECK: String = "wreck"
const KIND_CRATE: String = "crate"
const KIND_TREASURE: String = "treasure"
const KINDS: Array[String] = [KIND_WRECK, KIND_CRATE, KIND_TREASURE]

var site_kind: String = KIND_WRECK
var site_id: int = -1


func type() -> String:
	return "work_site"


func _write_order_fields(d: Dictionary) -> void:
	d["site_kind"] = site_kind
	d["site_id"] = site_id


func _read_order_fields(d: Dictionary) -> bool:
	var kind: Variant = d.get("site_kind", null)
	var id: Variant = d.get("site_id", null)
	if not kind is String or not KINDS.has(kind):
		return false
	if not (id is int or (id is float and id == floorf(id))):
		return false
	site_kind = kind
	site_id = int(id)
	return true
