class_name ShipSelection
extends RefCounted
## Which of the player's ships the player is commanding. Only own ships can be
## selected; `changed` tells views to redraw.

signal changed
## The player actively chose a ship (see pick); never emitted by start or validate.
signal picked(ship_id: int)

var captain_id: int = -1
var selected_id: int = -1


## Starts on the captain's first ship (-1 if it has none).
func start(state: VoyageState, new_captain_id: int) -> void:
	captain_id = new_captain_id
	var ship: Ship = state.first_ship_of(captain_id)
	selected_id = ship.id if ship != null else -1


## Selects `ship_id` if it is one of the player's ships. False (and no change) otherwise.
func select(state: VoyageState, ship_id: int) -> bool:
	var ship: Ship = state.get_ship(ship_id)
	if ship == null or ship.captain_id != captain_id:
		return false
	if ship_id != selected_id:
		selected_id = ship_id
		changed.emit()
	return true


## The player's own act of selecting (map tap, ship strip): select, then `picked`.
func pick(state: VoyageState, ship_id: int) -> bool:
	if not select(state, ship_id):
		return false
	picked.emit(ship_id)
	return true


## Falls back to the lowest own ship id if the selected ship is gone.
func validate(state: VoyageState) -> void:
	var ship: Ship = state.get_ship(selected_id)
	if ship != null and ship.captain_id == captain_id:
		return
	var first: Ship = state.first_ship_of(captain_id)
	var fallback: int = first.id if first != null else -1
	if fallback != selected_id:
		selected_id = fallback
		changed.emit()
