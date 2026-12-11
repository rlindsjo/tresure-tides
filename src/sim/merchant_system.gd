class_name MerchantSystem
extends RefCounted
## Merchants (spec M3 T4): spawning at the map edge, port choice, sailing,
## trading and leaving. Hits and raid penalties are at the end (T5).
##
## Per tick, in this order: port safety entries are created for new ports,
## a merchant spawns when one is due, then every merchant (id order) advances.
## Draws from state.rng in a fixed order: spawn edge, edge cell, cargo count,
## one kind per item, the role (passer if under MERCHANT_PASSER_PERCENT; then, after the spawn, the next-spawn jitter). A due spawn
## that finds no edge cell reaching a port spawns nothing and is rescheduled like
## a normal spawn; with no port accepting merchants it spawns one that just leaves. Merchants move along their
## path at a constant speed (no turn rate), so the waypoint step is its own few
## lines here rather than the ship's MovementSystem.

const EVENT_MERCHANT_SPAWNED: String = "merchant_spawned"
const EVENT_MERCHANT_TRADED: String = "merchant_traded"
const EVENT_MERCHANT_LEFT: String = "merchant_left"
const EVENT_MERCHANT_HIT: String = "merchant_hit"
const EVENT_MERCHANT_DRENCHED: String = "merchant_drenched"
const TICK_SECONDS: float = 1.0 / float(SimConstants.TICKS_PER_SECOND)
const REACHED_EPSILON: float = 0.0001


## Tick number at which the first merchant is due: 200 plus or minus the jitter.
static func first_spawn_tick(rng: SeededRandom) -> int:
	var jitter: int = SimConstants.MERCHANT_SPAWN_JITTER_TICKS
	return SimConstants.MERCHANT_FIRST_SPAWN_TICKS + rng.randi_range(-jitter, jitter)


static func run(state: VoyageState, nav: NavGrid, events: Array[GameEvent]) -> void:
	Ports.ensure_safety(state)
	if state.tick >= state.next_merchant_tick \
			and state.merchants.size() < SimConstants.MERCHANT_MAX_ALIVE:
		_spawn(state, nav, events)
	var kept: Array[Merchant] = []
	for m: Merchant in state.merchants:
		if _advance(state, nav, m, events):
			kept.append(m)
	state.merchants = kept


# --- spawning ---

static func _spawn(state: VoyageState, nav: NavGrid, events: Array[GameEvent]) -> void:
	var cells: Array[Vector2i] = _spawn_cells(state, nav)
	if not cells.is_empty():
		var cell: Vector2i = cells[state.rng.randi_range(0, cells.size() - 1)]
		var m := Merchant.new()
		m.id = state.next_merchant_id
		m.position = Vector2(cell) + Vector2(0.5, 0.5)
		var count: int = state.rng.randi_range(SimConstants.MERCHANT_CARGO_MIN,
			SimConstants.MERCHANT_CARGO_MAX)
		for i: int in count:
			m.cargo.append(Cargo.KINDS[state.rng.randi_range(0, Cargo.KINDS.size() - 1)])
		# The role is always drawn (fixed draw order), after the cargo kinds.
		var passer: bool = state.rng.randi_range(0, 99) < SimConstants.MERCHANT_PASSER_PERCENT
		var choice: Dictionary = {} if passer else Ports.choose(state, nav, m.position)
		state.next_merchant_id += 1
		if passer:
			m.role = Merchant.Role.PASSER
			m.path = _far_edge_path(state, nav, m.position)
		elif choice.is_empty():
			# No port accepts merchants: it crosses the map and leaves unpaid.
			m.cargo.clear()
			_start_leaving(state, nav, m)
		else:
			m.port_key = choice["port"].key
			m.path = choice["path"]
		m.starting_cargo = m.cargo.size()
		state.merchants.append(m)
		events.append(GameEvent.make(EVENT_MERCHANT_SPAWNED, state.tick,
			{"merchant_id": m.id, "port_key": m.port_key, "cell": [cell.x, cell.y]}))
	var jitter: int = SimConstants.MERCHANT_SPAWN_JITTER_TICKS
	state.next_merchant_tick = state.tick + SimConstants.MERCHANT_SPAWN_TICKS \
		+ state.rng.randi_range(-jitter, jitter)


## Sailable edge cells that reach a port, of the drawn edge or the next edge in
## order (0 top, 1 right, 2 bottom, 3 left) when it has none. Empty if no edge
## qualifies.
static func _spawn_cells(state: VoyageState, nav: NavGrid) -> Array[Vector2i]:
	var first_edge: int = state.rng.randi_range(0, 3)
	var reach: PackedByteArray = _reach_ports(state, nav)
	var width: int = state.map.width
	for k: int in 4:
		var out: Array[Vector2i] = []
		for cell: Vector2i in _edge_cells(state.map, (first_edge + k) % 4):
			if reach[cell.y * width + cell.x] == 1:
				out.append(cell)
		if not out.is_empty():
			return out
	return []


## 1 for every cell connected by sea to some port dock. Four-neighbour
## connectivity equals NavGrid's (diagonals need both orthogonal cells open).
static func _reach_ports(state: VoyageState, nav: NavGrid) -> PackedByteArray:
	var width: int = state.map.width
	var height: int = state.map.height
	var seen := PackedByteArray()
	seen.resize(width * height)
	var queue: Array[Vector2i] = []
	for p: Ports.Port in Ports.all(state):
		if nav.is_sailable(p.cell) and seen[p.cell.y * width + p.cell.x] == 0:
			seen[p.cell.y * width + p.cell.x] = 1
			queue.append(p.cell)
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cur + step
			if nav.is_sailable(next) and seen[next.y * width + next.x] == 0:
				seen[next.y * width + next.x] = 1
				queue.append(next)
	return seen


## Sailable cells along one map edge, by increasing coordinate.
static func _edge_cells(map: SeaMap, edge: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	match edge:
		0, 2:
			var y: int = 0 if edge == 0 else map.height - 1
			for x: int in map.width:
				if Passability.is_open(map, Vector2i(x, y)):
					out.append(Vector2i(x, y))
		_:
			var x: int = map.width - 1 if edge == 1 else 0
			for y: int in map.height:
				if Passability.is_open(map, Vector2i(x, y)):
					out.append(Vector2i(x, y))
	return out


# --- one merchant ---

## Advances one merchant by a tick. False when it is removed.
static func _advance(state: VoyageState, nav: NavGrid, m: Merchant, events: Array[GameEvent]) -> bool:
	match m.mode:
		Merchant.Mode.SAILING when m.role == Merchant.Role.PASSER:
			if _move(m, SimConstants.MERCHANT_SPEED_TILES_PER_S):
				events.append(GameEvent.make(EVENT_MERCHANT_LEFT, state.tick,
					{"merchant_id": m.id, "cargo": m.cargo.size()}))
				return false
		Merchant.Mode.SAILING:
			if Ports.find(state, m.port_key) == null:
				_reroute(state, nav, m)
			if m.mode == Merchant.Mode.SAILING \
					and _move(m, SimConstants.MERCHANT_SPEED_TILES_PER_S):
				_arrive(state, nav, m)
		Merchant.Mode.TRADING:
			m.trade_ticks -= 1
			if Ports.find(state, m.port_key) == null:
				_start_leaving(state, nav, m)
			elif m.trade_ticks <= 0:
				_finish_trade(state, nav, m, events)
		Merchant.Mode.FLEEING:
			_move(m, SimConstants.MERCHANT_FLEE_SPEED_TILES_PER_S)
		Merchant.Mode.LEAVING:
			_move(m, SimConstants.MERCHANT_SPEED_TILES_PER_S)
	if m.is_untouchable() and m.path.is_empty():
		events.append(GameEvent.make(EVENT_MERCHANT_LEFT, state.tick,
			{"merchant_id": m.id, "cargo": m.cargo.size()}))
		return false
	return true


## Reached its dock: trade, unless the port is gone or now refuses (then choose
## again once, and leave if no port is left).
static func _arrive(state: VoyageState, nav: NavGrid, m: Merchant) -> void:
	var port: Ports.Port = Ports.find(state, m.port_key)
	if port == null or Ports.safety(state, m.port_key) < SimConstants.PORT_SAFETY_REFUSE_BELOW:
		_reroute(state, nav, m)
		return
	m.mode = Merchant.Mode.TRADING
	m.trade_ticks = SimConstants.MERCHANT_TRADE_TICKS


## Picks a new port from the merchant's position, or starts leaving.
static func _reroute(state: VoyageState, nav: NavGrid, m: Merchant) -> void:
	var choice: Dictionary = Ports.choose(state, nav, m.position)
	if choice.is_empty():
		_start_leaving(state, nav, m)
		return
	m.mode = Merchant.Mode.SAILING
	m.port_key = choice["port"].key
	m.path = choice["path"]


## Pays the port's owner at once and starts leaving.
static func _finish_trade(state: VoyageState, nav: NavGrid, m: Merchant,
		events: Array[GameEvent]) -> void:
	var port: Ports.Port = Ports.find(state, m.port_key)
	var payout: int = m.cargo.size() if port.is_home else m.cargo.size() / 2
	# The player's dock trade fee (VoyageBonuses), rounded down; 100 for everybody else.
	payout = payout * VoyageBonuses.value(state, port.owner_id,
		VoyageBonuses.TRADE_FEE_PERCENT) / 100
	state.get_captain(port.owner_id).banked_gold += payout
	m.cargo.clear()
	events.append(GameEvent.make(EVENT_MERCHANT_TRADED, state.tick,
		{"merchant_id": m.id, "port_key": port.key, "captain_id": port.owner_id,
			"payout": payout}))
	_start_leaving(state, nav, m)


## Heads for the nearest edge cell that the route reaches (ties: lower y, then
## lower x). Without a route the path stays empty and the caller removes it.
static func _start_leaving(state: VoyageState, nav: NavGrid, m: Merchant) -> void:
	m.mode = Merchant.Mode.LEAVING
	m.trade_ticks = 0
	m.port_key = ""
	m.path = _exit_path(state, nav, m.position)


static func _exit_path(state: VoyageState, nav: NavGrid, position: Vector2) -> Array[Vector2i]:
	return _edge_path(state, nav, position, false)


## Route of a passer: to the reachable edge cell farthest from where it spawned.
static func _far_edge_path(state: VoyageState, nav: NavGrid, position: Vector2) -> Array[Vector2i]:
	return _edge_path(state, nav, position, true)


## Path to the nearest (or farthest) edge cell that a route reaches; ties: lower y, then lower x.
static func _edge_path(state: VoyageState, nav: NavGrid, position: Vector2,
		farthest: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for edge: int in 4:
		for cell: Vector2i in _edge_cells(state.map, edge):
			if not cells.has(cell):
				cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: float = position.distance_squared_to(Vector2(a) + Vector2(0.5, 0.5))
		var db: float = position.distance_squared_to(Vector2(b) + Vector2(0.5, 0.5))
		if da != db:
			return (da > db) if farthest else (da < db)
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	var from_cell := Vector2i(floori(position.x), floori(position.y))
	for cell: Vector2i in cells:
		var path: Array[Vector2i] = nav.find_path(from_cell, cell)
		if not path.is_empty():
			return path
	return []


## Moves along the path for one tick. True when the path is empty afterwards.
static func _move(m: Merchant, speed: float) -> bool:
	var budget: float = speed * TICK_SECONDS
	while budget > 0.0 and not m.path.is_empty():
		var target := Vector2(m.path[0]) + Vector2(0.5, 0.5)
		var to_target: Vector2 = target - m.position
		var dist: float = to_target.length()
		if dist < REACHED_EPSILON or dist <= budget:
			m.position = target
			m.path.remove_at(0)
			budget -= dist
		else:
			m.position += to_target / dist * budget
			budget = 0.0
	return m.path.is_empty()


# --- paint hits (spec M3 T5) ---

## A paint ball hit `m`: it drops up to MERCHANT_HIT_CARGO_DROP items as crates,
## the raid penalties apply, and on the third hit it drops everything left and
## flees to the nearest edge. Does nothing for a fleeing or leaving merchant.
static func hit(state: VoyageState, nav: NavGrid, m: Merchant, shooter_captain_id: int,
		events: Array[GameEvent]) -> void:
	if m.is_untouchable():
		return
	m.hits += 1
	var drenched: bool = m.hits >= SimConstants.MERCHANT_MAX_HITS
	var count: int = m.cargo.size() if drenched \
		else mini(SimConstants.MERCHANT_HIT_CARGO_DROP, m.cargo.size())
	for i: int in count:
		var kind: String = m.cargo.pop_front()
		DroppedCrateSystem.spawn(state, m.position, kind, DroppedCrate.SOURCE_MERCHANT, -1)
	events.append(GameEvent.make(EVENT_MERCHANT_HIT, state.tick,
		{"merchant_id": m.id, "captain_id": shooter_captain_id, "hits": m.hits,
			"dropped": count}))
	PortSafety.on_merchant_hit(state, m, shooter_captain_id, events)
	if drenched:
		m.mode = Merchant.Mode.FLEEING
		m.trade_ticks = 0
		m.port_key = ""
		m.path = _exit_path(state, nav, m.position)
		# Bounty: a share of the starting cargo (the cargo already dropped counts).
		var bounty: int = m.starting_cargo * SimConstants.MERCHANT_BOUNTY_PERCENT / 100
		var shooter: Captain = state.get_captain(shooter_captain_id)
		if shooter != null:
			shooter.banked_gold += bounty
		events.append(GameEvent.make(EVENT_MERCHANT_DRENCHED, state.tick,
			{"merchant_id": m.id, "captain_id": shooter_captain_id, "bounty": bounty}))
