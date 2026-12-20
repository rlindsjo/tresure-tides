extends GutTest
## Dock work (banking, claiming) goes before salvage and digging.

const SLOOP: int = ShipClass.Kind.SLOOP


func test_at_home_dock_needs_a_stopped_ship_on_its_own_dock_even_when_empty() -> void:
	var v: Voyage = _home_beside_wreck()
	var state: VoyageState = v.get_state()
	var ship: Ship = state.ships[0]
	assert_true(DockWork.at_home_dock(state, ship))
	assert_false(DockWork.can_bank(state, ship), "empty hold: nothing to bank")
	ship.path = [Vector2i(1, 0)] as Array[Vector2i]
	assert_false(DockWork.at_home_dock(state, ship), "sailing")
	ship.path.clear()
	ship.position = Vector2(3.5, 0.5)
	assert_false(DockWork.at_home_dock(state, ship), "elsewhere")
	ship.position = Vector2(7.5, 3.5)
	assert_false(DockWork.at_home_dock(state, ship), "another captain's dock")


## The wreck's landing is the home dock unless another one is given.
func _home_beside_wreck(landing: Vector2i = Vector2i(0, 0)) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(8, 4),
		[Vector2i(0, 0), Vector2i(7, 3)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(1, 1),
		["wood", "wood", "wood", "wood"] as Array[String], 2, false, landing)] as Array[WreckSite]
	return Voyage.create(m, 1, 60.0, [SLOOP, SLOOP] as Array[int])


func test_home_dock_banks_everything_before_salvaging_the_wreck_beside_it() -> void:
	var v: Voyage = _home_beside_wreck()
	var ship: Ship = v.get_state().ships[0]
	ship.cargo = ["fish", "fish", "fish"] as Array[String]
	ship.purse = 4
	var events: Array[GameEvent] = SimHelpers.run_events(v, 40)
	assert_eq(SimHelpers.of_type(events, BankingSystem.EVENT_ITEM_BANKED).size(), 4)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 0)
	assert_eq(v.get_state().wrecks[0].cargo.size(), 4, "wreck untouched while banking")


func test_after_banking_with_an_empty_hold_salvage_starts_and_its_loot_is_banked_next() -> void:
	var v: Voyage = _home_beside_wreck()
	var ship: Ship = v.get_state().ships[0]
	ship.purse = 1
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.run_events(v, 10)  # purse banked at tick 9
	assert_eq(ship.purse, 0)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 50)  # ticks 10..59: salvage runs
	assert_eq(SimHelpers.of_type(events, BankingSystem.EVENT_ITEM_BANKED).size(), 0)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)
	events = SimHelpers.run_events(v, 10)  # tick 70 completes salvage (started at 10)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)
	assert_eq(ship.cargo.size(), 3)
	# Carrying something again: banking goes first, salvage does not restart.
	events = SimHelpers.run_events(v, 40)
	assert_true(ship.cargo.is_empty())
	assert_eq(v.get_state().get_captain(1).banked_wood, 3)
	assert_eq(v.get_state().get_captain(1).banked_gold, 1 + 2)


func test_salvage_in_progress_yields_when_the_ship_picks_up_something_at_home() -> void:
	var v: Voyage = _home_beside_wreck()
	var ship: Ship = v.get_state().ships[0]
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 30)
	assert_eq(ship.action_kind, Ship.ActionKind.SALVAGE)
	ship.purse = 3
	v.step()
	assert_eq(ship.action_kind, Ship.ActionKind.BANK)
	assert_eq(ship.action_progress_ticks, 1)
	SimHelpers.step_n(v, 9)
	assert_eq(v.get_state().get_captain(1).banked_gold, 3)


func test_ship_away_from_home_salvages_even_when_carrying_things() -> void:
	var v: Voyage = _home_beside_wreck(Vector2i(2, 1))
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(2, 1))
	ship.purse = 3
	SimHelpers.order_work(v, ship, "wreck", 1)
	SimHelpers.step_n(v, 60)
	assert_eq(ship.purse, 5)
