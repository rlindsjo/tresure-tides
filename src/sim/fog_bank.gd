class_name FogBank
extends RefCounted
## Reads the active fog bank event (spec M4 T4): inside it everybody sees only
## FOG_BANK_VISION, and a target inside it is seen only from within that range.


## The active fog bank event, or null.
static func active(state: VoyageState) -> VoyageEvent:
	var e: VoyageEvent = state.event
	if e != null and e.kind == VoyageEvent.KIND_FOG_BANK and e.is_active():
		return e
	return null


## True if `position` (tile units) is inside an active fog bank (boundary included).
static func contains(state: VoyageState, position: Vector2) -> bool:
	var e: VoyageEvent = active(state)
	if e == null:
		return false
	return position.distance_to(centre_of(e)) <= SimConstants.FOG_BANK_RADIUS_TILES


static func centre_of(e: VoyageEvent) -> Vector2:
	var cell: Vector2i = e.params["cell"]
	return Vector2(cell) + Vector2(0.5, 0.5)


## Vision apothem for an observer of `captain_id` at `position`: the captain's
## radius (VoyageBonuses, lighthouse) outside a bank, FOG_BANK_VISION inside one
## (the bank limits everybody alike, bonus or not).
static func apothem_for(state: VoyageState, position: Vector2, captain_id: int = -1) -> float:
	if contains(state, position):
		return SimConstants.FOG_BANK_VISION
	return VoyageBonuses.vision_radius(state, captain_id)
