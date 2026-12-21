class_name CommandSystem
extends RefCounted
## Applies the commands due this tick: pending commands whose tick has come,
## ordered by (captain id, submission order). Every command names the ship it
## orders; a ship that is unknown or another captain's is rejected.

const EVENT_ORDER_REJECTED: String = "order_rejected"

var _nav: NavGrid


func _init(nav: NavGrid) -> void:
	_nav = nav


func run(state: VoyageState, events: Array[GameEvent]) -> void:
	var due: Array[int] = []  # indices into state.pending
	for i: int in state.pending.size():
		if state.pending[i].tick <= state.tick:
			due.append(i)
	# Indices grow with submission order, so comparing them keeps ties stable.
	due.sort_custom(func(a: int, b: int) -> bool:
		var ca: int = state.pending[a].captain_id
		var cb: int = state.pending[b].captain_id
		return a < b if ca == cb else ca < cb)
	var applied: Array[Command] = []
	for i: int in due:
		var cmd: Command = state.pending[i]
		applied.append(cmd)
		_apply(state, cmd, events)
	var remaining: Array[Command] = []
	for cmd: Command in state.pending:
		if not applied.has(cmd):
			remaining.append(cmd)
	state.pending = remaining


func _apply(state: VoyageState, cmd: Command, events: Array[GameEvent]) -> void:
	if not cmd is ShipCommand:
		_reject(state, cmd, "unsupported_command", events)
		return
	var ship: Ship = state.get_ship((cmd as ShipCommand).ship_id)
	if ship == null or ship.captain_id != cmd.captain_id:
		_reject(state, cmd, "not_your_ship", events)
	elif ship.drenched_ticks > 0 and not cmd is CancelCommand:
		_reject(state, cmd, "drenched", events)
	elif cmd is SailToCommand:
		_sail_to(state, ship, (cmd as SailToCommand).target, events, cmd)
	elif cmd is ClaimCommand:
		_claim(state, ship, cmd as ClaimCommand, events)
	elif cmd is WorkSiteCommand:
		var work_reason: String = WorkOrders.order(state, _nav, ship, cmd as WorkSiteCommand)
		if work_reason != "":
			_reject(state, cmd, work_reason, events)
		else:
			WorkOrders.check_at_order(state, ship, events)
	elif cmd is CancelCommand:
		ship.clear_order()
		ship.clear_target()
	elif cmd is TargetCommand:
		var target_reason: String = _target(state, ship, cmd as TargetCommand)
		if target_reason != "":
			_reject(state, cmd, target_reason, events)
	elif cmd is BuyShipCommand:
		var reason: String = ShipPurchase.buy(state, ship, events,
			(cmd as BuyShipCommand).ship_class)
		if reason != "":
			_reject(state, cmd, reason, events)
	else:
		_reject(state, cmd, "unsupported_command", events)


## Sets the ship's target. "" on success, else the rejection reason. A merchant
## that is fleeing or leaving cannot be targeted ("no_target").
static func _target(state: VoyageState, ship: Ship, cmd: TargetCommand) -> String:
	var position: Vector2
	if cmd.target_kind == TargetCommand.KIND_MERCHANT:
		var merchant: Merchant = _merchant(state, cmd.target_id)
		if merchant == null or merchant.is_untouchable():
			return "no_target"
		position = merchant.position
	elif cmd.target_kind == TargetCommand.KIND_SHIP:
		var target: Ship = state.get_ship(cmd.target_id)
		if target == null:
			return "no_target"
		if target.captain_id == ship.captain_id:
			return "own_ship"
		position = target.position
	else:
		return "no_target"
	if not Visibility.can_see(state, ship.captain_id, position):
		return "not_visible"
	ship.target_kind = cmd.target_kind
	ship.target_id = cmd.target_id
	ship.target_unseen_ticks = 0
	ship.target_aim_offset = cmd.aim_offset
	return ""


static func _merchant(state: VoyageState, id: int) -> Merchant:
	for m: Merchant in state.merchants:
		if m.id == id:
			return m
	return null


func _sail_to(state: VoyageState, ship: Ship, target: Vector2i, events: Array[GameEvent],
		cmd: Command) -> void:
	var route: Array[Vector2i] = _nav.find_path(ship.cell(), target)
	if route.is_empty():
		_reject(state, cmd, "unreachable", events)
		return
	ship.path = without_own_cell(route)
	ship.clear_action()  # a new order always ends work, even to the ship's own cell
	ship.order_kind = Ship.OrderKind.SAIL
	ship.order_island_id = -1
	ship.work = null


func _claim(state: VoyageState, ship: Ship, cmd: ClaimCommand, events: Array[GameEvent]) -> void:
	var island: IslandSite = state.map.get_island(cmd.island_id)
	if island == null or not island.harbour:
		_reject(state, cmd, "not_a_harbour_island", events)
		return
	var route: Array[Vector2i] = _nav.find_path(ship.cell(), island.dock)
	if route.is_empty():
		_reject(state, cmd, "unreachable", events)
		return
	ship.path = without_own_cell(route)
	ship.clear_action()
	ship.order_kind = Ship.OrderKind.CLAIM
	ship.order_island_id = island.id
	ship.work = null


## The route starts at the ship's own cell. Drop that first cell when there is
## somewhere further to go: route[1] is a neighbour (diagonals need both
## orthogonal cells to be sea), so the straight line from anywhere in the
## current cell to route[1]'s centre stays on sea. A one-cell route is kept.
static func without_own_cell(route: Array[Vector2i]) -> Array[Vector2i]:
	if route.size() >= 2:
		return route.slice(1)
	return route


func _reject(state: VoyageState, cmd: Command, reason: String, events: Array[GameEvent]) -> void:
	var ship_id: int = (cmd as ShipCommand).ship_id if cmd is ShipCommand else -1
	events.append(GameEvent.make(EVENT_ORDER_REJECTED, state.tick,
		{"captain_id": cmd.captain_id, "ship_id": ship_id, "command": cmd.type(),
			"reason": reason}))
