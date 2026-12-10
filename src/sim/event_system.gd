class_name EventSystem
extends RefCounted
## Runs the voyage's one event once per tick (spec M4 T4), after dropped crates.
## planned -> active on start_tick; an active event finishes on its last tick
## (state.tick + 1 == end_tick). The active branch runs right after begin, so the
## instant reveal starts and ends on the same tick. Movement and fog run earlier in
## the tick, so effects read "active" on start_tick + 1 through end_tick - 1.
## Fog bank and tailwind have no per-tick work: their effects are read through FogBank
## and Tailwind. The serpent acts here (SerpentEvent), after collect and dropped grabs.

const EVENT_STARTED: String = "event_started"
const EVENT_ENDED: String = "event_ended"


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	var e: VoyageEvent = state.event
	if e == null or e.phase == VoyageEvent.PHASE_DONE:
		return
	if e.phase == VoyageEvent.PHASE_PLANNED:
		if state.tick != e.start_tick:
			return
		e.phase = VoyageEvent.PHASE_ACTIVE
		events.append(GameEvent.make(EVENT_STARTED, state.tick,
			{"kind": e.kind, "start_tick": e.start_tick, "end_tick": e.end_tick,
				"params": e.params_to_dict()}))
		if e.kind == VoyageEvent.KIND_TREASURE_REVEAL:
			TreasureRevealEvent.begin(state, events)
	if e.kind == VoyageEvent.KIND_SERPENT:
		SerpentEvent.tick(state, e, events)
	if state.tick + 1 == e.end_tick:
		e.phase = VoyageEvent.PHASE_DONE
		events.append(GameEvent.make(EVENT_ENDED, state.tick, {"kind": e.kind}))
