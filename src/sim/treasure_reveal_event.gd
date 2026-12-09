class_name TreasureRevealEvent
extends RefCounted
## Sudden treasure reveal (spec M4 T4): every captain, in id order, learns the nearest
## unknown spot from their lowest-id ship, REVEAL_EVENT_COUNT times. Emits the
## filtered treasure_revealed event per spot learned.


static func begin(state: VoyageState, events: Array[GameEvent]) -> void:
	for captain: Captain in state.captains:
		var ship: Ship = state.first_ship_of(captain.id)
		if ship == null:
			continue
		for i: int in SimConstants.REVEAL_EVENT_COUNT:
			if TreasureReveal.reveal_nearest(state, captain, ship.cell(), events) < 0:
				break
