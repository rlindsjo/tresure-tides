class_name BuyShipCommand
extends ShipCommand
## Order a stopped ship at its captain's harbour to buy another ship. The
## ship_id is the buyer; `ship_class` names the class to buy ("sloop",
## "brigantine" or "galleon"; the sim checks the captain may buy it).
## A sloop order writes no ship_class key, so it serialises as before M5.

const DEFAULT_CLASS: String = "sloop"

var ship_class: String = DEFAULT_CLASS


func type() -> String:
	return "buy_ship"


func _write_order_fields(d: Dictionary) -> void:
	if ship_class != DEFAULT_CLASS:
		d["ship_class"] = ship_class


## A missing ship_class means a sloop; present, it must be a non-empty String.
func _read_order_fields(d: Dictionary) -> bool:
	var v: Variant = d.get("ship_class", DEFAULT_CLASS)
	if not v is String or (v as String).is_empty():
		return false
	ship_class = v
	return true
