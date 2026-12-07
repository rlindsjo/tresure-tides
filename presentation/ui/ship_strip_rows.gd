class_name ShipStripRows
extends RefCounted
## The ship strip's content: one row per ship of the captain, in ship id order.


## Rows {ship_id, number (1-based), slot, color, cargo, capacity, purse, selected,
## coverage (paint 0..100), drenched}.
static func rows(state: VoyageState, captain_id: int, selected_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var captain: Captain = state.get_captain(captain_id)
	if captain == null:
		return out
	var number: int = 1
	for ship: Ship in state.ships_of(captain_id):
		out.append({"ship_id": ship.id, "number": number, "slot": captain.slot,
			"color": ViewConstants.slot_color(captain.slot),
			"cargo": ship.cargo.size(), "capacity": ShipClass.cargo_slots(ship.ship_class),
			"purse": ship.purse, "selected": ship.id == selected_id,
			"coverage": ship.paint_coverage, "drenched": ship.drenched_ticks > 0})
		number += 1
	return out


## "2/3" cargo text of a row.
static func cargo_text(row: Dictionary) -> String:
	return "%d/%d" % [row["cargo"], row["capacity"]]
