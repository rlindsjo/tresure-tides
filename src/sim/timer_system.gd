class_name TimerSystem
extends RefCounted
## Ends the voyage once the full duration has been run.

const EVENT_VOYAGE_ENDED: String = "voyage_ended"


## Call before state.tick is advanced: the step being run is the last one when
## tick + 1 reaches the duration. The event carries the tick being run.
static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	if not state.ended and state.tick + 1 >= state.duration_ticks:
		state.ended = true
		events.append(GameEvent.make(EVENT_VOYAGE_ENDED, state.tick))
