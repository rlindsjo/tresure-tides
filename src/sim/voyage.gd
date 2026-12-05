class_name Voyage
extends RefCounted
## Owns a VoyageState and runs the fixed-order tick loop.
##
## step() runs tick number state.tick: apply commands due, movement, fog
## (T6/T7 add crates, salvage, claims, income, banking, respawn in between),
## then advances state.tick and runs the timer. After duration_ticks steps
## the voyage has ended and further steps change nothing.

var _state: VoyageState
var _nav: NavGrid
var _command_system: CommandSystem
var _events: Array[GameEvent] = []


## One captain and ship per map.home_docks slot; ship_classes[i] is slot i's
## class. Returns null if the sizes differ or a class is invalid.
static func create(map: SeaMap, seed_value: int, duration_seconds: float,
		ship_classes: Array[int]) -> Voyage:
	if map == null or ship_classes.size() != map.home_docks.size():
		return null
	for kind: int in ship_classes:
		if not ShipClass.is_valid(kind):
			return null
	var state := VoyageState.new()
	state.map = map
	state.rng = SeededRandom.new(seed_value)
	state.duration_ticks = SimConstants.seconds_to_ticks(duration_seconds)
	var centre := Vector2(map.width, map.height) / 2.0
	for slot: int in map.home_docks.size():
		var dock: Vector2i = map.home_docks[slot]
		var captain := Captain.new()
		captain.id = state.ids.allocate()
		captain.slot = slot
		captain.home_dock = dock
		captain.fog.resize(map.width * map.height)
		captain.fog.fill(0)
		var ship := Ship.new()
		ship.captain_id = captain.id
		ship.ship_class = ship_classes[slot]
		ship.position = Vector2(dock) + Vector2(0.5, 0.5)
		ship.heading = (centre - ship.position).angle()
		FogSystem.reveal(captain, map, ship.position)
		state.captains.append(captain)
		state.ships.append(ship)
	return Voyage.from_state(state)


static func from_state(state: VoyageState) -> Voyage:
	var v := Voyage.new()
	v._state = state
	v._nav = NavGrid.new(state.map)
	v._command_system = CommandSystem.new(v._nav)
	return v


func get_state() -> VoyageState:
	return _state


## Queues a copy of the command. False if its tick has already run, the
## voyage has ended, or the captain is unknown.
func submit(cmd: Command) -> bool:
	if _state.ended or cmd.tick < _state.tick or _state.get_captain(cmd.captain_id) == null:
		return false
	var copy: Command = Command.from_dict(cmd.to_dict())
	if copy == null:
		return false
	_state.pending.append(copy)
	return true


func step() -> void:
	if _state.ended:
		return
	_command_system.run(_state, _events)
	MovementSystem.run(_state, _events)
	FogSystem.run(_state, _events)
	_state.tick += 1
	TimerSystem.run(_state, _events)


func drain_events() -> Array[GameEvent]:
	var out: Array[GameEvent] = _events
	_events = []
	return out


func run_until_end() -> void:
	while not _state.ended:
		step()
