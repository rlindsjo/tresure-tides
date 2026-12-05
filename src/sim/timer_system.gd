class_name TimerSystem
extends RefCounted
## Ends the voyage once the full duration has been run.

const EVENT_VOYAGE_ENDED: String = "voyage_ended"


## Call after state.tick has been advanced.
static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	if not state.ended and state.tick >= state.duration_ticks:
		state.ended = true
		events.append(GameEvent.make(EVENT_VOYAGE_ENDED, state.tick))
