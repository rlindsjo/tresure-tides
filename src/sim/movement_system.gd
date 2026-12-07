class_name MovementSystem
extends RefCounted
## Moves every ship along its path (spec "Sailing").
##
## Per tick the ship turns toward the next waypoint centre at its turn rate,
## then moves straight at that point at speed * max(0.3, cos(angle diff)).
## Time left in the tick after reaching a waypoint carries on to the next one
## (the turn budget of the tick is shared across waypoints), so straight paths do not
## lose time at each cell. The first waypoint is the ship's own cell or a
## neighbour of it (diagonal only past sea corners), and every later segment
## joins sea cell centres the same way, so the ship never leaves the sea.

const EVENT_SHIP_ARRIVED: String = "ship_arrived"
const MIN_SPEED_FACTOR: float = 0.3
const REACHED_EPSILON: float = 0.0001
const TICK_SECONDS: float = 1.0 / float(SimConstants.TICKS_PER_SECOND)


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if _move(ship):
			events.append(GameEvent.make(EVENT_SHIP_ARRIVED, state.tick,
				{"captain_id": ship.captain_id, "ship_id": ship.id, "cell": [ship.cell().x, ship.cell().y]}))
			if ship.order_kind == Ship.OrderKind.SAIL:
				ship.clear_order()


## Advances one ship by one tick. Returns true if its path emptied this tick.
static func _move(ship: Ship) -> bool:
	if ship.path.is_empty() or ship.drenched_ticks > 0:
		return false
	var speed: float = ShipClass.speed(ship.ship_class) \
		* PaintRules.speed_factor(ship.paint_coverage)
	var turn_rate: float = ShipClass.turn_rate(ship.ship_class)
	var time_left: float = TICK_SECONDS
	var turn_left: float = turn_rate * TICK_SECONDS  # one tick never turns more
	while time_left > 0.0 and not ship.path.is_empty():
		var target := Vector2(ship.path[0]) + Vector2(0.5, 0.5)
		var to_target: Vector2 = target - ship.position
		var dist: float = to_target.length()
		if dist < REACHED_EPSILON:
			ship.position = target
			ship.path.remove_at(0)
			continue
		var desired: float = to_target.angle()
		var diff: float = angle_difference(ship.heading, desired)
		var turn: float = clampf(diff, -turn_left, turn_left)
		turn_left -= absf(turn)
		ship.heading = wrapf(ship.heading + turn, -PI, PI)
		var left: float = angle_difference(ship.heading, desired)
		var v: float = speed * maxf(MIN_SPEED_FACTOR, cos(left))
		var reach_time: float = dist / v
		if reach_time <= time_left:
			ship.position = target
			ship.path.remove_at(0)
			time_left -= reach_time
		else:
			ship.position += to_target / dist * v * time_left
			time_left = 0.0
	return ship.path.is_empty()
