class_name PortSafety
extends RefCounted
## Port safety changes (spec M3 T5): raid penalties from merchant hits and the
## slow recovery. The values live in state.port_safety (see Ports).
##
## on_merchant_hit: the first hit by a captain on a merchant is a raid: every port
## of that captain loses RAID_PENALTY_OWN (reason "raid"). Every hit, any shooter,
## also costs each port (any owner) whose dock centre is within RAID_NEAR_TILES
## (inclusive) of the merchant RAID_PENALTY_NEAR (reason "near_raid"). Values clamp
## at 0. Ports in key order, own penalty before near penalty.
##
## recover: on every PORT_RECOVER_TICKS-th tick (tick > 0) each port gains
## PORT_RECOVER_POINTS, capped at PORT_SAFETY_MAX, unless a penalty hit it less
## than PORT_RECOVER_TICKS ticks ago (state.port_last_raid_tick).

const EVENT_PORT_SAFETY_CHANGED: String = "port_safety_changed"

const REASON_RAID: String = "raid"
const REASON_NEAR_RAID: String = "near_raid"
const REASON_RECOVERY: String = "recovery"


static func on_merchant_hit(state: VoyageState, merchant: Merchant, shooter_captain_id: int,
		events: Array[GameEvent]) -> void:
	if not merchant.raiders.has(shooter_captain_id):
		merchant.raiders.append(shooter_captain_id)
		merchant.raiders.sort()
		for port: Ports.Port in Ports.of_captain(state, shooter_captain_id):
			_penalise(state, port, SimConstants.RAID_PENALTY_OWN, REASON_RAID, events)
	for port: Ports.Port in Ports.all(state):
		if port.centre().distance_to(merchant.position) <= SimConstants.RAID_NEAR_TILES:
			_penalise(state, port, SimConstants.RAID_PENALTY_NEAR, REASON_NEAR_RAID, events)


static func recover(state: VoyageState, events: Array[GameEvent]) -> void:
	if state.tick <= 0 or state.tick % SimConstants.PORT_RECOVER_TICKS != 0:
		return
	for port: Ports.Port in Ports.all(state):
		if state.port_last_raid_tick.has(port.key) \
				and state.tick - int(state.port_last_raid_tick[port.key]) \
					< SimConstants.PORT_RECOVER_TICKS:
			continue
		_write(state, port, mini(Ports.safety(state, port.key) + SimConstants.PORT_RECOVER_POINTS,
			SimConstants.PORT_SAFETY_MAX), REASON_RECOVERY, events)


static func _penalise(state: VoyageState, port: Ports.Port, amount: int, reason: String,
		events: Array[GameEvent]) -> void:
	state.port_last_raid_tick[port.key] = state.tick
	_write(state, port, maxi(Ports.safety(state, port.key) - amount, 0), reason, events)


static func _write(state: VoyageState, port: Ports.Port, value: int, reason: String,
		events: Array[GameEvent]) -> void:
	var old: int = Ports.safety(state, port.key)
	state.port_safety[port.key] = value
	if value != old:
		events.append(GameEvent.make(EVENT_PORT_SAFETY_CHANGED, state.tick,
			{"port_key": port.key, "captain_id": port.owner_id, "old": old, "new": value,
				"reason": reason}))
