class_name TreasureRespawn
extends RefCounted
## Dug treasure comes back on the same site after a delay (BAL-4), hidden again:
## every captain forgets it, so only a new reveal shows it. Draws only from
## `state.treasure_rng`, so every other random stream is untouched.

const EVENT_TREASURE_RESPAWNED: String = "treasure_respawned"


## Ticks until a spot dug now comes back; one draw.
static func delay(state: VoyageState) -> int:
	return SimConstants.TREASURE_RESPAWN_TICKS + state.treasure_rng.randi_range(
		-SimConstants.TREASURE_RESPAWN_JITTER_TICKS, SimConstants.TREASURE_RESPAWN_JITTER_TICKS)


## Same timing as CrateSystem.respawn: back during the step of tick respawn_at.
static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for spot: TreasureSpot in state.treasure:  # sorted by id
		if not spot.dug or spot.respawn_at > state.tick:
			continue
		spot.dug = false
		spot.respawn_at = -1
		for captain: Captain in state.captains:
			captain.known_treasure.erase(spot.id)
		events.append(GameEvent.make(EVENT_TREASURE_RESPAWNED, state.tick, {"spot_id": spot.id}))
