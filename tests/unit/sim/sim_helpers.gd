class_name SimHelpers
extends RefCounted
## Builders shared by sim tests.


## Voyage on a map built from rows; docks are the home docks (slot order).
static func voyage(rows: Array[String], docks: Array[Vector2i], classes: Array[int],
		seconds: float = 60.0, seed_value: int = 1) -> Voyage:
	var m: SeaMap = MapFixtures.from_rows(rows)
	m.home_docks = docks
	return Voyage.create(m, seed_value, seconds, classes)


## Orders the captain's first ship (ship_id -1 if the captain is unknown).
static func sail(v: Voyage, captain_id: int, tick: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id_of(v, captain_id)
	c.tick = tick
	c.target = target
	return c


## A work order for the captain's first ship (ship_id -1 if the captain is unknown).
static func work(v: Voyage, captain_id: int, tick: int, kind: String, site_id: int) -> WorkSiteCommand:
	var c := WorkSiteCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id_of(v, captain_id)
	c.tick = tick
	c.site_kind = kind
	c.site_id = site_id
	return c


## Orders `ship` to work a site (a WorkSiteCommand at the current tick).
static func order_work(v: Voyage, ship: Ship, kind: String, site_id: int) -> bool:
	var c := WorkSiteCommand.new()
	c.captain_id = ship.captain_id
	c.ship_id = ship.id
	c.tick = v.get_state().tick
	c.site_kind = kind
	c.site_id = site_id
	return v.submit(c)


## Runs steps until `ship` has no work plan and no action (at most `limit`),
## returning every event; asserts nothing.
static func run_until_work_done(v: Voyage, ship: Ship, limit: int = 2000) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	var n: int = 0
	while n < limit and (ship.work != null or ship.action_kind != Ship.ActionKind.NONE or n == 0):
		v.step()
		out.append_array(v.drain_events())
		n += 1
	return out


static func ship_id_of(v: Voyage, captain_id: int) -> int:
	var ship: Ship = v.get_state().first_ship_of(captain_id)
	return ship.id if ship != null else -1


## Adds another ship for a captain (buying ships is not built yet): the next
## free id, placed at the centre of `cell`, kept sorted by id.
static func add_ship(v: Voyage, captain_id: int, cell: Vector2i) -> Ship:
	var state: VoyageState = v.get_state()
	var ship := Ship.new()
	ship.id = state.ids.allocate()
	ship.captain_id = captain_id
	ship.position = Vector2(cell) + Vector2(0.5, 0.5)
	state.ships.append(ship)
	return ship


static func empty_sea(w: int, h: int) -> Array[String]:
	var rows: Array[String] = []
	for y: int in h:
		rows.append(".".repeat(w))
	return rows


static func step_n(v: Voyage, n: int) -> void:
	for i: int in n:
		v.step()


## Map from rows with the given home docks; add sites before Voyage.create.
static func map(rows: Array[String], docks: Array[Vector2i]) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	m.home_docks = docks
	return m


## `landing` defaults to the tile itself (a ship stops on the wreck's tile).
static func wreck_site(id: int, tile: Vector2i, cargo: Array[String], gold: int = 0,
		piece: bool = false, landing: Vector2i = Ship.NO_CELL) -> WreckSite:
	var w := WreckSite.new()
	w.id = id
	w.tile = tile
	w.landing = tile if landing == Ship.NO_CELL else landing
	w.cargo = cargo
	w.gold = gold
	w.map_piece = piece
	w.boat_tiles = 0  # fixtures row nothing; rowing has its own tests
	return w


## The beach defaults to the tile (walk 0), so the dig takes the base time.
static func treasure_site(id: int, tile: Vector2i, access: Vector2i,
		walk_tiles: int = 0) -> TreasureSite:
	var t := TreasureSite.new()
	t.id = id
	t.tile = tile
	t.access = access
	t.beach = tile
	t.walk_tiles = walk_tiles
	t.boat_tiles = 0
	return t


static func beach_crate_site(id: int, tile: Vector2i, landing: Vector2i) -> BeachCrateSite:
	var b := BeachCrateSite.new()
	b.id = id
	b.tile = tile
	b.landing = landing
	b.beach = tile
	b.boat_tiles = 0  # NB: Crate.from_dict rejects wood with 0, set 1 before any snapshot round trip
	return b


static func harbour(id: int, tile: Vector2i, dock: Vector2i) -> IslandSite:
	var i := IslandSite.new()
	i.id = id
	i.tiles = [tile] as Array[Vector2i]
	i.harbour = true
	i.dock = dock
	return i


static func claim(v: Voyage, captain_id: int, tick: int, island_id: int) -> ClaimCommand:
	var c := ClaimCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id_of(v, captain_id)
	c.tick = tick
	c.island_id = island_id
	return c


## Moves a captain's ship to the centre of a cell.
static func put(v: Voyage, captain_id: int, cell: Vector2i) -> Ship:
	var ship: Ship = v.get_state().first_ship_of(captain_id)
	ship.position = Vector2(cell) + Vector2(0.5, 0.5)
	return ship


## Runs n steps and returns every event they produced.
static func run_events(v: Voyage, n: int) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for i: int in n:
		v.step()
		out.append_array(v.drain_events())
	return out


static func of_type(events: Array[GameEvent], type: String) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type == type:
			out.append(e)
	return out


## Pushes the first merchant spawn out of reach so a test sees no merchant income, events or rng draws.
static func quiet(v: Voyage) -> Voyage:
	v.get_state().next_merchant_tick = 1000000
	return v


## A fog bank event at `cell` starting at `start` (phase planned).
static func fog_event(cell: Vector2i, start: int) -> VoyageEvent:
	var e := VoyageEvent.new()
	e.kind = VoyageEvent.KIND_FOG_BANK
	e.start_tick = start
	e.end_tick = start + SimConstants.FOG_BANK_TICKS
	e.seed = 7
	e.params = {"cell": cell, "radius": SimConstants.FOG_BANK_RADIUS_TILES}
	return e


## A sudden treasure reveal starting at `start` (phase planned).
static func reveal_event(start: int) -> VoyageEvent:
	var e := VoyageEvent.new()
	e.kind = VoyageEvent.KIND_TREASURE_REVEAL
	e.start_tick = start
	e.end_tick = start + 1
	e.seed = 7
	return e


## A tailwind event with the given lanes (each a dictionary with from and to cells).
static func tailwind_event(lanes: Array, start: int) -> VoyageEvent:
	var e := VoyageEvent.new()
	e.kind = VoyageEvent.KIND_TAILWIND
	e.start_tick = start
	e.end_tick = start + SimConstants.LANE_TICKS
	e.seed = 7
	e.params = {"lanes": lanes}
	return e


## A sea serpent starting at `cell` (waypoint = start, cooldown 0), phase planned.
static func serpent_event(cell: Vector2i, start: int) -> VoyageEvent:
	var e := VoyageEvent.new()
	e.kind = VoyageEvent.KIND_SERPENT
	e.start_tick = start
	e.end_tick = start + SimConstants.SERPENT_TICKS
	e.seed = 7
	e.params = {"start": cell, "pos": Vector2(cell) + Vector2(0.5, 0.5),
		"waypoint": cell, "cooldown_until": 0}
	return e
