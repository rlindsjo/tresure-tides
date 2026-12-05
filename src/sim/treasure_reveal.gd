class_name TreasureReveal
extends RefCounted
## Reveals treasure spots to a captain (map pieces now; bottles and the map
## maker later use the same rule). The treasure_revealed event goes into the
## shared event stream: presentation and AI must filter it by captain_id so a
## captain never learns another captain's spot.

const EVENT_TREASURE_REVEALED: String = "treasure_revealed"


## Reveals to `captain` the undug spot they do not know yet that is nearest by
## sea distance from `origin` (ties: lowest spot id; spots with no sea route
## are skipped). Returns the spot id, or -1 if none qualified.
static func reveal_nearest(state: VoyageState, captain: Captain, origin: Vector2i,
		events: Array[GameEvent]) -> int:
	var field: DistanceField = DistanceField.from(state.map, origin)
	var best: TreasureSpot = null
	var best_dist: float = INF
	for spot: TreasureSpot in state.treasure:  # sorted by id, so ties keep the first
		if spot.dug or captain.known_treasure.has(spot.id):
			continue
		var dist: float = field.distance_to(spot.access)
		if dist < best_dist:
			best_dist = dist
			best = spot
	if best == null:
		return -1
	captain.known_treasure.append(best.id)
	events.append(GameEvent.make(EVENT_TREASURE_REVEALED, state.tick,
		{"captain_id": captain.id, "spot_id": best.id}))
	return best.id
