class_name Voyage
extends RefCounted
## Owns a VoyageState and runs the fixed-order tick loop.
##
## step() runs tick number state.tick: apply commands due, work orders (gone or
## full sites end), movement, fog,
## crates, bottles, salvage/dig, claim, island income, banking, paint (drench countdown,
## cannons and balls in flight, then scrubbing and cleaning), merchants, dropped crates, the event,
## catch-up ranking and bottle spawn, crate respawn, treasure respawn, then the
## timer, then advances state.tick. After duration_ticks steps the
## voyage has ended and further steps change nothing.
## Event tick convention: every event emitted during a step carries the tick
## being run (state.tick before the increment), including voyage_ended, which
## therefore carries duration_ticks - 1.

var _state: VoyageState
var _nav: NavGrid
var _command_system: CommandSystem
var _events: Array[GameEvent] = []


## One captain, then one starting ship, per map.home_docks slot; ship_classes[i] is slot i's
## class. `bonuses` are the player's harbour bonuses (VoyageBonuses; empty means none),
## recorded in the state. Returns null if the sizes differ, a class is invalid, the
## bonuses are malformed or the duration rounds to zero ticks or less.
static func create(map: SeaMap, seed_value: int, duration_seconds: float,
		ship_classes: Array[int], event_override: VoyageEvent = null,
		bonuses: Dictionary = {}) -> Voyage:
	if map == null or ship_classes.size() != map.home_docks.size():
		return null
	var clean_bonuses: Variant = VoyageBonuses.normalised(bonuses)
	if clean_bonuses == null:
		return null
	for kind: int in ship_classes:
		if not ShipClass.is_valid(kind):
			return null
	var duration_ticks: int = SimConstants.seconds_to_ticks(duration_seconds)
	if duration_ticks <= 0:
		return null
	var state := VoyageState.new()
	state.map = map
	state.rng = SeededRandom.new(seed_value)
	state.duration_ticks = duration_ticks
	state.bonuses = clean_bonuses
	var centre := Vector2(map.width, map.height) / 2.0
	for slot: int in map.home_docks.size():
		var dock: Vector2i = map.home_docks[slot]
		var captain := Captain.new()
		captain.id = state.ids.allocate()
		captain.slot = slot
		captain.home_dock = dock
		captain.fog.resize(map.width * map.height)
		captain.fog.fill(0)
		state.captains.append(captain)
	# Ship ids come after all captain ids, in slot order.
	for captain: Captain in state.captains:
		var ship := Ship.new()
		ship.id = state.ids.allocate()
		ship.captain_id = captain.id
		ship.ship_class = ship_classes[captain.slot]
		ship.position = Vector2(captain.home_dock) + Vector2(0.5, 0.5)
		ship.heading = (centre - ship.position).angle()
		FogSystem.reveal(captain, map, ship.position,
			VoyageBonuses.vision_radius(state, captain.id))
		state.ships.append(ship)
	_add_loot(state)
	var start_events: Array[GameEvent] = []
	_give_start_map_pieces(state, start_events)
	Ports.ensure_safety(state)
	state.next_merchant_tick = MerchantSystem.first_spawn_tick(state.rng)
	state.bottle_rng = SeededRandom.new(seed_value ^ SimConstants.BOTTLE_SALT)
	state.next_bottle_tick = SimConstants.BOTTLE_FIRST_TICK + BottleSystem.jitter(state)
	state.treasure_rng = SeededRandom.new(seed_value ^ SimConstants.TREASURE_SALT)
	if event_override != null:
		event_override.phase = VoyageEvent.PHASE_PLANNED
		state.event = event_override
	else:
		state.event = EventPlanner.plan(map, seed_value, duration_ticks)
	var voyage: Voyage = Voyage.from_state(state)
	voyage._events = start_events
	return voyage


## The player's start map pieces (map maker): each reveals the undug spot nearest
## the home dock, like a salvaged piece. No random draws, so other streams stay.
## Its treasure_revealed events are the voyage's first drained events.
static func _give_start_map_pieces(state: VoyageState, events: Array[GameEvent]) -> void:
	for captain: Captain in state.captains:
		var pieces: int = VoyageBonuses.value(state, captain.id, VoyageBonuses.START_MAP_PIECES)
		for i: int in pieces:
			TreasureReveal.reveal_nearest(state, captain, captain.home_dock, events)


## Fish crates (ids 0..F-1 from crate_points), beach crates (next ids, map
## order; kind fixed per source, no rng draws), wrecks, treasure and harbour
## island claims, each sorted by id.
static func _add_loot(state: VoyageState) -> void:
	var map: SeaMap = state.map
	for i: int in map.crate_points.size():
		var crate := Crate.new()
		crate.id = i
		crate.tile = map.crate_points[i]
		crate.landing = crate.tile
		crate.kind = "fish"
		crate.beach = crate.tile
		state.crates.append(crate)
	for site: BeachCrateSite in map.beach_crates:
		var crate := Crate.new()
		crate.id = state.crates.size()
		crate.tile = site.tile
		crate.landing = site.landing
		crate.kind = "wood"
		crate.beach = site.beach
		crate.walk_tiles = site.walk_tiles
		crate.boat_tiles = site.boat_tiles
		state.crates.append(crate)
	for site: WreckSite in map.wrecks:
		state.wrecks.append(Wreck.from_site(site))
	state.wrecks.sort_custom(func(a: Wreck, b: Wreck) -> bool: return a.id < b.id)
	for site: TreasureSite in map.treasure_spots:
		state.treasure.append(TreasureSpot.from_site(site))
	state.treasure.sort_custom(func(a: TreasureSpot, b: TreasureSpot) -> bool: return a.id < b.id)
	for island: IslandSite in map.islands:
		if island.harbour:
			var claim := IslandClaim.new()
			claim.island_id = island.id
			state.claims.append(claim)
	state.claims.sort_custom(func(a: IslandClaim, b: IslandClaim) -> bool:
		return a.island_id < b.island_id)


## Generates the map from map_seed (3 or 4 captains) and creates the voyage on
## it; sim_seed drives everything random during the voyage. Null if no map can
## be generated or `create` refuses the rest.
static func create_from_seed(map_seed: int, sim_seed: int, captain_count: int,
		duration_seconds: float, ship_classes: Array[int], bonuses: Dictionary = {}) -> Voyage:
	var map: SeaMap = MapGenerator.generate(map_seed, captain_count)
	if map == null:
		return null
	return create(map, sim_seed, duration_seconds, ship_classes, null, bonuses)


static func from_state(state: VoyageState) -> Voyage:
	var v := Voyage.new()
	v._state = state
	v._nav = NavGrid.new(state.map)
	v._command_system = CommandSystem.new(v._nav)
	return v


func get_state() -> VoyageState:
	return _state


## Queues a copy of the command. False if its tick has already run, the
## voyage has ended, the tick is at or after the duration, or the captain is
## unknown.
func submit(cmd: Command) -> bool:
	if _state.ended or cmd.tick < _state.tick or cmd.tick >= _state.duration_ticks \
			or _state.get_captain(cmd.captain_id) == null:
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
	WorkOrders.run(_state, _events)
	MovementSystem.run(_state, _events)
	FogSystem.run(_state, _events)
	CrateSystem.collect(_state, _events)
	BottleSystem.collect(_state, _events)
	SalvageSystem.run(_state, _events)
	ClaimSystem.run(_state, _events)
	IncomeSystem.run(_state, _events)
	BankingSystem.run(_state, _events)
	PaintSystem.countdown(_state, _events)
	CannonSystem.run(_state, _nav, _events)
	PaintSystem.upkeep(_state)
	MerchantSystem.run(_state, _nav, _events)
	PortSafety.recover(_state, _events)
	DroppedCrateSystem.run(_state, _events)
	EventSystem.run(_state, _events)
	CatchUp.update(_state, _events)
	BottleSystem.spawn(_state, _events)
	CrateSystem.respawn(_state, _events)
	TreasureRespawn.run(_state, _events)
	TimerSystem.run(_state, _events)
	_state.tick += 1


## The final standings once the voyage has ended, else null.
func result() -> VoyageResult:
	if not _state.ended:
		return null
	return VoyageResult.from_state(_state)


func drain_events() -> Array[GameEvent]:
	var out: Array[GameEvent] = _events
	_events = []
	return out


func run_until_end() -> void:
	while not _state.ended:
		step()
