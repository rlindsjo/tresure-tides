class_name HarbourRules
extends RefCounted
## Applies harbour commands (docs/specs/m5.md "Rules"). Each returns OK or an
## error code; a rejected command changes nothing beyond the advance(now) that
## every command runs first.

const OK: String = "ok"
const UNKNOWN_BUILDING: String = "unknown_building"
const MAX_LEVEL: String = "max_level"
const UNDER_CONSTRUCTION: String = "under_construction"
const UNKNOWN_PLOT: String = "unknown_plot"
const PLOT_NOT_BUILDABLE: String = "plot_not_buildable"
const PLOT_OCCUPIED: String = "plot_occupied"
const NOT_ENOUGH_RESOURCES: String = "not_enough_resources"
## Collect on a building that exists in the table but does not produce.
const NOT_PRODUCER: String = "not_producer"
## Collect on a producer that is absent or still at level 0.
const NOT_BUILT: String = "not_built"
const ALREADY_CREDITED: String = "already_credited"
## credit_voyage with a result that has no row for the player.
const NO_PLAYER_ROW: String = "no_player_row"
## Captain id of the player in a VoyageResult: ids start at 1 (IdAllocator) and
## slot 0's captain is allocated first.
const PLAYER_CAPTAIN: int = 1


## Pays the player's row of a finished voyage into the stock once per serial:
## gold += gold + bonus, wood += wood, fish += fish (clamped to RESOURCE_MAX),
## then last_credited_serial = serial. A serial at or below the last credited
## one is rejected (already_credited), so crediting is idempotent.
static func credit_voyage(state: HarbourState, result: VoyageResult, serial: int,
		now: int) -> String:
	state.advance(now)
	if serial <= state.last_credited_serial:
		return ALREADY_CREDITED
	var row: Dictionary = result.row_for(PLAYER_CAPTAIN)
	if row.is_empty():
		return NO_PLAYER_ROW
	state.add_stock(int(row["gold"]) + int(row["bonus"]), int(row["wood"]), int(row["fish"]))
	state.last_credited_serial = serial
	return OK


## Settles a producer at t = max(now, last_seen) and moves its stored units
## into the stock (clamped to RESOURCE_MAX; the excess is lost). Nothing stored
## is an ok no-op. An upgrading producer (level >= 1) can be collected.
static func collect(state: HarbourState, cmd: CollectCommand) -> String:
	state.advance(cmd.now)
	var id: String = cmd.building
	if not BuildingData.exists(id):
		return UNKNOWN_BUILDING
	if not BuildingData.is_producer(id):
		return NOT_PRODUCER
	var b: HarbourBuilding = state.buildings.get(id, null)
	if b == null or b.level < 1:
		return NOT_BUILT
	b.settle(state.last_seen)
	if BuildingData.PRODUCES[id] == "wood":
		state.add_stock(0, b.stored, 0)
	else:
		state.add_stock(0, 0, b.stored)
	b.stored = 0
	return OK


## Starts a first build or a one-level upgrade. Errors are checked in spec order;
## the plot is checked only for a first build. On success the cost is deducted
## and the work ends at t + build seconds (0 s builds complete at once).
static func build(state: HarbourState, cmd: BuildCommand) -> String:
	state.advance(cmd.now)
	var t: int = state.last_seen
	var id: String = cmd.building
	if not BuildingData.exists(id):
		return UNKNOWN_BUILDING
	var b: HarbourBuilding = state.buildings.get(id, null)
	var target: int = (b.level if b != null else 0) + 1
	if target > BuildingData.max_level(id):
		return MAX_LEVEL
	if b != null and b.is_busy():
		return UNDER_CONSTRUCTION
	if b == null:
		var err: String = _plot_error(state, cmd.plot)
		if err != OK:
			return err
	var c: Array[int] = BuildingData.cost(id, target)
	if state.gold < c[0] or state.wood < c[1] or state.fish < c[2]:
		return NOT_ENOUGH_RESOURCES
	state.gold -= c[0]
	state.wood -= c[1]
	state.fish -= c[2]
	if b == null:
		b = HarbourBuilding.new()
		b.id = id
		b.plot = cmd.plot
		state.buildings[id] = b
	b.upgrade_to = target
	b.ready_at = t + BuildingData.build_seconds(id, target)
	if b.ready_at == t:
		b.complete()
	return OK


static func _plot_error(state: HarbourState, plot: int) -> String:
	if not BuildingData.is_plot(plot):
		return UNKNOWN_PLOT
	if not BuildingData.is_building_plot(plot):
		return PLOT_NOT_BUILDABLE
	if state.building_on_plot(plot) != null:
		return PLOT_OCCUPIED
	return OK
