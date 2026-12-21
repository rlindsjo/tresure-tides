class_name WorkOrders
extends RefCounted
## Work orders (M2e): "work this site" gives the ship a plan (stop cell, beach,
## boat and walk lengths) and a path to the stop; `SalvageSystem` then works the
## planned site only. Close ships take the direct route (the nearest legal stop
## by straight line, BeachPlanner.pick); far ships sail to the site's reference
## stop and work on arrival.
##
## `run` goes right after the commands in a tick: a site that is gone (taken,
## dug, forgotten, erased) or that no longer fits the hold ends the order, the
## ship stops where it is and a `work_cancelled` event says why.

const EVENT_WORK_CANCELLED: String = "work_cancelled"
const REASON_GONE: String = "gone"
const REASON_NO_SPACE: String = "no_space"
const NO_SITE: Vector2i = Vector2i(-1, -1)


## Sets the plan, path and order of `ship` for `cmd`. "" on success, else the
## rejection reason: unknown_site, not_known, no_stop or unreachable.
static func order(state: VoyageState, nav: NavGrid, ship: Ship, cmd: WorkSiteCommand) -> String:
	var tile: Vector2i = site_tile(state, cmd.site_kind, cmd.site_id)
	if tile == NO_SITE:
		return "unknown_site"
	if cmd.site_kind == WorkSiteCommand.KIND_TREASURE \
			and not state.get_captain(ship.captain_id).known_treasure.has(cmd.site_id):
		return "not_known"
	var map: SeaMap = state.map
	var chosen: BeachOption
	if BeachPlanner.is_close(map, BeachPlanner.island_of(map, tile), ship.position):
		var options: Array[BeachOption] = BeachPlanner.candidates(map, tile,
			cap_walk(cmd.site_kind), fixed_ticks(cmd.site_kind), {},
			cmd.site_kind != WorkSiteCommand.KIND_CRATE)
		if options.is_empty():
			return "no_stop"
		var field: DistanceField = BeachPlanner.reach_field(map, ship.cell(), options)
		chosen = BeachPlanner.pick(options, ship.cell(),
			func(cell: Vector2i) -> bool: return field.is_reachable(cell))
		if chosen == null:
			return "unreachable"
	else:
		chosen = reference_stop(state, cmd.site_kind, cmd.site_id)
	var route: Array[Vector2i] = nav.find_path(ship.cell(), chosen.stop)
	if route.is_empty():
		return "unreachable"
	var plan := WorkPlan.new()
	plan.site_kind = cmd.site_kind
	plan.site_id = cmd.site_id
	plan.stop = chosen.stop
	plan.beach = chosen.beach
	plan.boat_tiles = chosen.boat
	plan.walk_tiles = chosen.walk
	ship.path = CommandSystem.without_own_cell(route)
	ship.clear_action()
	ship.order_kind = Ship.OrderKind.WORK
	ship.order_island_id = -1
	ship.work = plan
	return ""


## Ends the work order of every ship whose site is gone (every tick) or does not
## fit the hold (only on arrival at the stop: a hold that fills en route does not
## end the sail, the ship is refused at the stop).
static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if ship.work != null:
			cancel_if_unworkable(state, ship, ship.cell() == ship.work.stop, events)


## Order time: a site that does not fit the hold is refused at once.
static func check_at_order(state: VoyageState, ship: Ship, events: Array[GameEvent]) -> void:
	if ship.work != null:
		cancel_if_unworkable(state, ship, true, events)


static func cancel_if_unworkable(state: VoyageState, ship: Ship, check_space: bool,
		events: Array[GameEvent]) -> void:
	var reason: String = status(state, ship, ship.work)
	if reason == REASON_NO_SPACE and not check_space:
		return
	if reason != "":
		var plan: WorkPlan = ship.work
		ship.clear_order()
		ship.clear_action()
		events.append(GameEvent.make(EVENT_WORK_CANCELLED, state.tick,
			{"captain_id": ship.captain_id, "ship_id": ship.id, "site_kind": plan.site_kind,
				"site_id": plan.site_id, "reason": reason}))


## "" if the plan's site can be worked by `ship` now, else "gone" or "no_space".
## A gold-only wreck fits a full hold, a wood crate needs a free slot, treasure
## never blocks.
static func status(state: VoyageState, ship: Ship, plan: WorkPlan) -> String:
	var free: int = ShipClass.cargo_slots(ship.ship_class) - ship.cargo.size()
	match plan.site_kind:
		WorkSiteCommand.KIND_WRECK:
			var wreck: Wreck = state.get_wreck(plan.site_id)
			if wreck == null:
				return REASON_GONE
			return "" if wreck.has_loot_for(free) else REASON_NO_SPACE
		WorkSiteCommand.KIND_CRATE:
			var crate: Crate = state.get_crate(plan.site_id)
			if crate == null or not crate.is_beach() or not crate.is_present():
				return REASON_GONE
			return "" if free > 0 else REASON_NO_SPACE
		_:
			var spot: TreasureSpot = state.get_treasure(plan.site_id)
			var captain: Captain = state.get_captain(ship.captain_id)
			if spot == null or spot.dug or captain == null \
					or not captain.known_treasure.has(spot.id):
				return REASON_GONE
			return ""


## The site's land tile, or NO_SITE if there is no such workable site (a wood
## crate that is fish or absent, a dug spot). Treasure knowledge is not checked.
static func site_tile(state: VoyageState, kind: String, id: int) -> Vector2i:
	match kind:
		WorkSiteCommand.KIND_WRECK:
			var wreck: Wreck = state.get_wreck(id)
			return NO_SITE if wreck == null else wreck.tile
		WorkSiteCommand.KIND_CRATE:
			var crate: Crate = state.get_crate(id)
			if crate == null or not crate.is_beach() or not crate.is_present():
				return NO_SITE
			return crate.tile
		WorkSiteCommand.KIND_TREASURE:
			var spot: TreasureSpot = state.get_treasure(id)
			return NO_SITE if spot == null or spot.dug else spot.tile
	return NO_SITE


## The site's reference stop as a candidate: the fixed landing the map stored.
## Null if the site does not exist.
static func reference_stop(state: VoyageState, kind: String, id: int) -> BeachOption:
	var o := BeachOption.new()
	match kind:
		WorkSiteCommand.KIND_WRECK:
			var wreck: Wreck = state.get_wreck(id)
			if wreck == null:
				return null
			o.stop = wreck.landing
			o.beach = wreck.tile
			o.boat = wreck.boat_tiles
		WorkSiteCommand.KIND_CRATE:
			var crate: Crate = state.get_crate(id)
			if crate == null:
				return null
			o.stop = crate.landing
			o.beach = crate.beach
			o.boat = crate.boat_tiles
			o.walk = crate.walk_tiles
		WorkSiteCommand.KIND_TREASURE:
			var spot: TreasureSpot = state.get_treasure(id)
			if spot == null:
				return null
			o.stop = spot.access
			o.beach = spot.beach
			o.boat = spot.boat_tiles
			o.walk = spot.walk_tiles
		_:
			return null
	o.trip_ticks = fixed_ticks(kind) + SimConstants.row_ticks(o.boat) \
		+ 2 * o.walk * SimConstants.WALK_TICKS_PER_TILE
	return o


## Longest land walk a kind of site allows (a wreck is worked from its own tile).
static func cap_walk(kind: String) -> int:
	match kind:
		WorkSiteCommand.KIND_CRATE:
			return MapRules.CRATE_MAX_WALK
		WorkSiteCommand.KIND_TREASURE:
			return MapRules.TREASURE_MAX_WALK
	return 0


## The fixed work time of a kind of site, before rowing and walking.
static func fixed_ticks(kind: String) -> int:
	match kind:
		WorkSiteCommand.KIND_CRATE:
			return SimConstants.BEACH_CRATE_FETCH_TICKS
		WorkSiteCommand.KIND_TREASURE:
			return SimConstants.DIG_BASE_TICKS
	return SimConstants.SALVAGE_WORK_TICKS
