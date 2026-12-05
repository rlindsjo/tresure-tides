extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _state: VoyageState
var _player: int
var _rival: int
var _planner := ToastPlanner.new()


func before_each() -> void:
	var docks: Array[Vector2i] = [Vector2i(2, 2), Vector2i(20, 2)]
	var classes: Array[int] = [SLOOP, SLOOP]
	_state = SimHelpers.voyage(SimHelpers.empty_sea(30, 10), docks, classes).get_state()
	_player = _state.captain_for_slot(0).id
	_rival = _state.captain_for_slot(1).id


func _event(type: String, data: Dictionary, tick: int = 0) -> GameEvent:
	return GameEvent.make(type, tick, data)


func _plan(events: Array[GameEvent]) -> Array[Dictionary]:
	return _planner.plan(_state, events, _player)


func _crate(id: int, tile: Vector2i) -> void:
	var c := Crate.new()
	c.id = id
	c.tile = tile
	_state.crates.append(c)


func test_crate_collected_toasts_the_kind_at_the_crate() -> void:
	_crate(7, Vector2i(5, 4))
	var toasts: Array[Dictionary] = _plan([_event(CrateSystem.EVENT_CRATE_COLLECTED,
		{"captain_id": _player, "crate_id": 7, "kind": "fish"})] as Array[GameEvent])
	assert_eq(toasts.size(), 1)
	assert_eq(toasts[0]["text"], "+1 fish")
	assert_eq(toasts[0]["tile"], Vector2(5.5, 4.5))


func test_a_rivals_events_give_no_toast() -> void:
	_crate(7, Vector2i(5, 4))
	var toasts: Array[Dictionary] = _plan([
		_event(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": _rival, "crate_id": 7, "kind": "wood"}),
		_event(CommandSystem.EVENT_ORDER_REJECTED, {"captain_id": _rival, "command": "sail_to", "reason": "x"}),
		_event(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": _rival, "item": "gold", "amount": 3}),
		_event(BankingSystem.EVENT_BANKING_DONE, {"captain_id": _rival}),
	] as Array[GameEvent])
	assert_true(toasts.is_empty())


func test_order_rejected_says_cant_sail_there_at_the_ship() -> void:
	var toasts: Array[Dictionary] = _plan([_event(CommandSystem.EVENT_ORDER_REJECTED,
		{"captain_id": _player, "command": "sail_to", "reason": "unreachable"})] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Can't sail there")
	assert_eq(toasts[0]["tile"], _state.get_ship(_player).position)


func test_wreck_salvaged_lists_gold_and_cargo() -> void:
	var w := Wreck.new()
	w.id = 3
	w.tile = Vector2i(9, 5)
	_state.wrecks.append(w)
	var toasts: Array[Dictionary] = _plan([_event(SalvageSystem.EVENT_WRECK_SALVAGED,
		{"captain_id": _player, "wreck_id": 3, "gold": 8, "cargo": ["wood", "fish", "wood"],
			"map_piece": false})] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Salvaged: 8 gold, 2 wood, 1 fish")
	assert_eq(toasts[0]["tile"], Vector2(9.5, 5.5))


func test_treasure_dug_and_revealed_sit_on_the_spot() -> void:
	var spot := TreasureSpot.new()
	spot.id = 2
	spot.tile = Vector2i(12, 6)
	_state.treasure.append(spot)
	var toasts: Array[Dictionary] = _plan([
		_event(TreasureReveal.EVENT_TREASURE_REVEALED, {"captain_id": _player, "spot_id": 2}),
		_event(SalvageSystem.EVENT_TREASURE_DUG, {"captain_id": _player, "spot_id": 2, "gold": 50}),
	] as Array[GameEvent])
	assert_eq(toasts.size(), 2)
	assert_eq(toasts[0]["text"], "Treasure map!")
	assert_eq(toasts[1]["text"], "Treasure! +50 gold")
	assert_eq(toasts[1]["tile"], Vector2(12.5, 6.5))


func test_unknown_ids_give_no_toast_instead_of_crashing() -> void:
	var toasts: Array[Dictionary] = _plan([
		_event(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": _player, "crate_id": 99, "kind": "wood"}),
		_event(SalvageSystem.EVENT_WRECK_SALVAGED, {"captain_id": _player, "wreck_id": 99, "gold": 1, "cargo": []}),
		_event(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": _player, "island_id": 99, "previous_owner": -1}),
	] as Array[GameEvent])
	assert_true(toasts.is_empty())


func test_island_claimed_and_income_sit_at_the_dock() -> void:
	var island: IslandSite = SimHelpers.harbour(4, Vector2i(14, 5), Vector2i(14, 4))
	_state.map.islands.append(island)
	var toasts: Array[Dictionary] = _plan([
		_event(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": _player, "island_id": 4, "previous_owner": -1}),
		_event(IncomeSystem.EVENT_ISLAND_INCOME, {"captain_id": _player, "island_id": 4, "gold": 5}),
	] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Island claimed!")
	assert_eq(toasts[1]["text"], "+5 gold")
	assert_eq(toasts[1]["tile"], Vector2(14.5, 4.5))


func test_banked_items_are_summed_and_shown_when_the_stop_ends() -> void:
	_state.tick = 10
	var first: Array[Dictionary] = _plan([_event(BankingSystem.EVENT_ITEM_BANKED,
		{"captain_id": _player, "item": "wood", "amount": 1}, 10)] as Array[GameEvent])
	assert_true(first.is_empty())
	_state.tick = 20
	var second: Array[Dictionary] = _plan([_event(BankingSystem.EVENT_ITEM_BANKED,
		{"captain_id": _player, "item": "fish", "amount": 1}, 20)] as Array[GameEvent])
	assert_true(second.is_empty())
	_state.tick = 30
	var done: Array[Dictionary] = _plan([
		_event(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": _player, "item": "gold", "amount": 12}, 30),
		_event(BankingSystem.EVENT_BANKING_DONE, {"captain_id": _player}, 30),
	] as Array[GameEvent])
	assert_eq(done.size(), 1)
	assert_eq(done[0]["text"], "Banked 12 gold, 1 wood, 1 fish")
	assert_eq(done[0]["tile"], Vector2(2.5, 2.5))


func test_each_banking_stop_starts_a_fresh_sum() -> void:
	for round_ticks: int in [10, 100]:
		_state.tick = round_ticks
		var toasts: Array[Dictionary] = _plan([
			_event(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": _player, "item": "wood", "amount": 1}, round_ticks),
			_event(BankingSystem.EVENT_BANKING_DONE, {"captain_id": _player}, round_ticks),
		] as Array[GameEvent])
		assert_eq(toasts[0]["text"], "Banked 1 wood")


func test_an_interrupted_banking_stop_is_shown_once_it_goes_quiet() -> void:
	_state.tick = 10
	_plan([_event(BankingSystem.EVENT_ITEM_BANKED,
		{"captain_id": _player, "item": "wood", "amount": 1}, 10)] as Array[GameEvent])
	_state.tick = 10 + ToastPlanner.IDLE_TICKS
	assert_true(_plan([] as Array[GameEvent]).is_empty())
	_state.tick = 11 + ToastPlanner.IDLE_TICKS
	var toasts: Array[Dictionary] = _plan([] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Banked 1 wood")
	assert_true(_plan([] as Array[GameEvent]).is_empty())


func test_banking_done_without_items_gives_no_toast() -> void:
	var toasts: Array[Dictionary] = _plan([_event(BankingSystem.EVENT_BANKING_DONE,
		{"captain_id": _player})] as Array[GameEvent])
	assert_true(toasts.is_empty())
