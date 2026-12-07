class_name CannonSystem
extends RefCounted
## Targets, volleys and paint balls in flight (spec M3 T3), run in the paint
## step before the paint upkeep.
##
## fire: ships in id order. Reload counts down every tick. A ship with a ship
## target keeps it while its captain sees it (out of sight for TARGET_LOST_TICKS
## in a row, or gone: target_lost). It fires one ball per cannon when it is not
## drenched, reloaded, the target is alive, not drenched, within
## CANNON_RANGE_TILES (inclusive) and neither is within HOME_ZONE_TILES
## (inclusive) of any home dock. Balls aim at the target's position at fire time
## plus the ship's aim offset and resolve on arrive_tick, in id order.
## Merchants are not in the state yet (T4/T5): a merchant target is lost at once
## and a ball aimed at one misses.

const EVENT_SHOT_FIRED: String = "shot_fired"
const EVENT_SHOT_MISSED: String = "shot_missed"
const EVENT_SHIP_HIT: String = "ship_hit"
const EVENT_TARGET_LOST: String = "target_lost"

const MISS_DODGED: String = "dodged"
const MISS_DRENCHED: String = "drenched"
const MISS_GONE: String = "gone"


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	_fire(state, events)
	_resolve(state, events)


## True if `position` is within HOME_ZONE_TILES of the centre of any home dock.
static func in_home_zone(state: VoyageState, position: Vector2) -> bool:
	for dock: Vector2i in state.map.home_docks:
		if (Vector2(dock) + Vector2(0.5, 0.5)).distance_to(position) \
				<= SimConstants.HOME_ZONE_TILES:
			return true
	return false


static func _fire(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if ship.reload_ticks > 0:
			ship.reload_ticks -= 1
		if ship.target_kind == "":
			continue
		var target: Ship = _track(state, ship, events)
		if target == null or ship.reload_ticks > 0 or not ship.can_fire() \
				or target.drenched_ticks > 0:
			continue
		if ship.position.distance_to(target.position) > SimConstants.CANNON_RANGE_TILES \
				or in_home_zone(state, ship.position) or in_home_zone(state, target.position):
			continue
		_volley(state, ship, target, events)


## Keeps or drops the ship's target; returns the target ship if it is kept.
static func _track(state: VoyageState, ship: Ship, events: Array[GameEvent]) -> Ship:
	var target: Ship = null
	if ship.target_kind == TargetCommand.KIND_SHIP:
		target = state.get_ship(ship.target_id)
	if target == null:
		_lose_target(state, ship, MISS_GONE, events)
		return null
	if Visibility.can_see(state, ship.captain_id, target.position):
		ship.target_unseen_ticks = 0
		return target
	ship.target_unseen_ticks += 1
	if ship.target_unseen_ticks >= SimConstants.TARGET_LOST_TICKS:
		_lose_target(state, ship, "unseen", events)
		return null
	return target


static func _lose_target(state: VoyageState, ship: Ship, reason: String,
		events: Array[GameEvent]) -> void:
	events.append(GameEvent.make(EVENT_TARGET_LOST, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "target_kind": ship.target_kind,
			"target_id": ship.target_id, "reason": reason}))
	ship.clear_target()


static func _volley(state: VoyageState, ship: Ship, target: Ship,
		events: Array[GameEvent]) -> void:
	var aim: Vector2 = target.position + ship.target_aim_offset
	var side: Vector2 = (aim - ship.position).normalized().orthogonal()
	var count: int = ShipClass.cannons(ship.ship_class)
	var spread: float = ShipClass.ball_spread(ship.ship_class)
	var extent: float = float(count - 1) / 2.0
	for i: int in count:
		var ball := PaintBall.new()
		ball.id = state.next_ball_id
		state.next_ball_id += 1
		ball.shooter_ship_id = ship.id
		ball.shooter_captain_id = ship.captain_id
		ball.target_kind = ship.target_kind
		ball.target_id = ship.target_id
		ball.from = ship.position
		ball.to = aim
		if count > 1:
			ball.to += side * ((float(i) - extent) / extent * spread)
		ball.fire_tick = state.tick
		var flight: int = ceili(ship.position.distance_to(ball.to)
			/ SimConstants.BALL_SPEED_TILES_PER_S * SimConstants.TICKS_PER_SECOND)
		ball.arrive_tick = state.tick + maxi(1, flight)
		state.balls.append(ball)
		events.append(GameEvent.make(EVENT_SHOT_FIRED, state.tick,
			{"captain_id": ship.captain_id, "ship_id": ship.id, "ball_id": ball.id,
				"target_kind": ball.target_kind, "target_id": ball.target_id,
				"from": [ball.from.x, ball.from.y], "to": [ball.to.x, ball.to.y],
				"arrive_tick": ball.arrive_tick}))
	ship.reload_ticks = ShipClass.reload_ticks(ship.ship_class)


static func _resolve(state: VoyageState, events: Array[GameEvent]) -> void:
	var in_flight: Array[PaintBall] = []
	for ball: PaintBall in state.balls:
		if ball.arrive_tick > state.tick:
			in_flight.append(ball)
		else:
			_land(state, ball, events)
	state.balls = in_flight


static func _land(state: VoyageState, ball: PaintBall, events: Array[GameEvent]) -> void:
	var target: Ship = null
	if ball.target_kind == TargetCommand.KIND_SHIP:
		target = state.get_ship(ball.target_id)
	if target == null:
		_miss(state, ball, MISS_GONE, events)
	elif target.drenched_ticks > 0:
		_miss(state, ball, MISS_DRENCHED, events)
	elif target.position.distance_to(ball.to) > SimConstants.HIT_RADIUS_TILES:
		_miss(state, ball, MISS_DODGED, events)
	else:
		_hit(state, ball, target, events)


static func _hit(state: VoyageState, ball: PaintBall, target: Ship,
		events: Array[GameEvent]) -> void:
	var dropped: Array[String] = PaintRules.apply_hit(target, ball.shooter_captain_id, events,
		state.tick)
	for kind: String in dropped:
		DroppedCrateSystem.spawn(state, target.position, kind, DroppedCrate.SOURCE_SHIP,
			target.captain_id)
	events.append(GameEvent.make(EVENT_SHIP_HIT, state.tick,
		{"captain_id": target.captain_id, "ship_id": target.id, "ball_id": ball.id,
			"shooter_ship_id": ball.shooter_ship_id,
			"shooter_captain_id": ball.shooter_captain_id,
			"coverage": target.paint_coverage,
			"dropped_kind": dropped[0] if not dropped.is_empty() else "",
			"dropped_count": dropped.size()}))


static func _miss(state: VoyageState, ball: PaintBall, reason: String,
		events: Array[GameEvent]) -> void:
	events.append(GameEvent.make(EVENT_SHOT_MISSED, state.tick,
		{"captain_id": ball.shooter_captain_id, "ship_id": ball.shooter_ship_id,
			"ball_id": ball.id, "target_kind": ball.target_kind, "target_id": ball.target_id,
			"to": [ball.to.x, ball.to.y], "reason": reason}))
