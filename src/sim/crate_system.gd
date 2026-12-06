class_name CrateSystem
extends RefCounted
## Crate pickup and respawn (spec "Crates").
##
## collect: a ship whose cell is a present crate's tile and that has a free
## slot takes it. Ships are visited in ship id order, so when two ships
## qualify the lower id gets the crate.
## respawn: RESPAWN_TICKS after pickup the crate reappears with a fresh kind
## from the simulation rng (crates in id order). It appears even if a ship is
## sitting on the point; that ship takes it on the next tick if it has room.

const EVENT_CRATE_COLLECTED: String = "crate_collected"
const EVENT_CRATE_SPAWNED: String = "crate_spawned"
const RESPAWN_TICKS: int = 15 * SimConstants.TICKS_PER_SECOND


static func collect(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if ship.cargo.size() >= ShipClass.cargo_slots(ship.ship_class):
			continue
		var cell: Vector2i = ship.cell()
		for crate: Crate in state.crates:
			if crate.is_present() and crate.tile == cell:
				ship.cargo.append(crate.kind)
				crate.respawn_at = state.tick + RESPAWN_TICKS
				events.append(GameEvent.make(EVENT_CRATE_COLLECTED, state.tick,
					{"captain_id": ship.captain_id, "ship_id": ship.id, "crate_id": crate.id,
						"kind": crate.kind}))
				break


static func respawn(state: VoyageState, events: Array[GameEvent]) -> void:
	for crate: Crate in state.crates:
		if not crate.is_present() and crate.respawn_at <= state.tick:
			crate.kind = Cargo.KINDS[state.rng.randi_range(0, Cargo.KINDS.size() - 1)]
			crate.respawn_at = -1
			events.append(GameEvent.make(EVENT_CRATE_SPAWNED, state.tick,
				{"crate_id": crate.id, "kind": crate.kind}))
