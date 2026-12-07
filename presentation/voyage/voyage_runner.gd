class_name VoyageRunner
extends Node
## Owns a Voyage and runs it at the fixed 20 Hz tick, whatever the frame rate.
##
## Time is accumulated in integer microseconds so a tick is never skipped or
## doubled (0.05 s frames are exactly one tick). Presentation reads
## voyage.get_state(), the `ticked` events and the smoothed_* helpers; it
## changes the voyage only through submit_player().

signal ticked(events: Array[GameEvent])
signal ended(result: VoyageResult)

const MAX_STEPS_PER_FRAME: int = 8
const TICK_US: int = 1_000_000 / SimConstants.TICKS_PER_SECOND

var voyage: Voyage
var source: CommandSource
## AI captains of the voyage (null: every captain is driven by `source` or idle).
var ai: AiVoyage
var player_captain_id: int = -1
var speed: float = 1.0
var paused: bool = false

var _accumulator_us: int = 0
var _ended_emitted: bool = false
## Commands from the source that voyage.submit refused (a bug in the source).
var refused_source_commands: int = 0
var _warned_refused: bool = false
## The player's selected ship (see ShipSelection).
var selection := ShipSelection.new()
## ship_id -> {"position": Vector2, "heading": float} before the last step.
var _previous: Dictionary = {}


## The player is the captain in slot 0. `source` may be null.
func setup(new_voyage: Voyage, new_source: CommandSource = null) -> void:
	voyage = new_voyage
	source = new_source
	_accumulator_us = 0
	_ended_emitted = false
	refused_source_commands = 0
	_warned_refused = false
	_previous.clear()
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	player_captain_id = player.id if player != null else -1
	selection.start(state, player_captain_id)
	_record_previous()


func _process(delta: float) -> void:
	if voyage == null or paused or voyage.get_state().ended:
		return
	# Clamp first: a negative or huge delta must not lose ticks or overflow.
	var max_us: float = float((MAX_STEPS_PER_FRAME + 1) * TICK_US)
	_accumulator_us += int(clampf(round(delta * speed * 1_000_000.0), 0.0, max_us))
	var steps: int = 0
	while _accumulator_us >= TICK_US and steps < MAX_STEPS_PER_FRAME \
			and not voyage.get_state().ended:
		_accumulator_us -= TICK_US
		_step()
		steps += 1
	if _accumulator_us >= TICK_US:
		_accumulator_us %= TICK_US  # over the cap: drop the excess, never spiral


## Runs exactly one tick now (ignores pause and the accumulator).
func step_once() -> void:
	_step()


func _step() -> void:
	var state: VoyageState = voyage.get_state()
	if state.ended:
		return
	if source != null:
		for cmd: Command in source.commands_for_tick(state.tick):
			if not voyage.submit(cmd):
				refused_source_commands += 1
				if not _warned_refused:
					_warned_refused = true
					push_warning("VoyageRunner: command source gave a command the voyage refused (tick %d)." % state.tick)
	if ai != null:
		ai.drive()
	_record_previous()
	voyage.step()
	var events: Array[GameEvent] = voyage.drain_events()
	selection.validate(state)
	ticked.emit(events)
	if state.ended and not _ended_emitted:
		_ended_emitted = true
		ended.emit(VoyageResult.from_state(state))


## Stamps the command with the player and the next tick and submits it.
## False when a replay drives the voyage or the voyage rejects the command.
func submit_player(cmd: Command) -> bool:
	if voyage == null or player_captain_id < 0:
		return false
	if source != null and not source.accepts_player_commands():
		return false
	cmd.captain_id = player_captain_id
	cmd.tick = voyage.get_state().tick
	if ai != null:
		return ai.submit_human(cmd)  # also logs it, so the voyage can be replayed
	return voyage.submit(cmd)


## How far we are into the next tick, in [0, 1]; 1.0 once the voyage has ended
## so smoothed values equal the final state.
func alpha() -> float:
	if voyage != null and voyage.get_state().ended:
		return 1.0
	return float(_accumulator_us) / float(TICK_US)


## The ship the player is commanding (null if the player has none).
func selected_ship() -> Ship:
	return voyage.get_state().get_ship(selection.selected_id)


## Where ship `ship_id` is drawn: between its previous and current position.
## A ship with no recorded previous position (just bought) is at its spawn.
func smoothed_position(ship_id: int) -> Vector2:
	var ship: Ship = voyage.get_state().get_ship(ship_id)
	if ship == null:
		return Vector2.ZERO
	var prev: Vector2 = _previous.get(ship_id, {}).get("position", ship.position)
	return prev.lerp(ship.position, alpha())


func smoothed_heading(ship_id: int) -> float:
	var ship: Ship = voyage.get_state().get_ship(ship_id)
	if ship == null:
		return 0.0
	var prev: float = _previous.get(ship_id, {}).get("heading", ship.heading)
	return lerp_angle(prev, ship.heading, alpha())


func _record_previous() -> void:
	for ship: Ship in voyage.get_state().ships:
		_previous[ship.id] = {"position": ship.position, "heading": ship.heading}
