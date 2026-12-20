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
	assert_eq(toasts[0]["tile"], _state.first_ship_of(_player).position)


func test_wreck_salvaged_lists_gold_and_cargo() -> void:
	var toasts: Array[Dictionary] = _plan([_event(SalvageSystem.EVENT_WRECK_SALVAGED,
		{"captain_id": _player, "wreck_id": 3, "gold": 8, "cargo": ["wood", "fish", "wood"],
			"map_piece": false})] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Salvaged: 8 gold, 2 wood, 1 fish")
	assert_eq(toasts[0]["tile"], _state.first_ship_of(_player).position)


func test_treasure_revealed_sits_on_the_spot_and_dug_at_the_ship() -> void:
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
	assert_eq(toasts[0]["tile"], Vector2(12.5, 6.5))
	assert_eq(toasts[1]["tile"], _state.first_ship_of(_player).position)


func test_unknown_ids_give_no_toast_instead_of_crashing() -> void:
	var toasts: Array[Dictionary] = _plan([
		_event(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": _player, "crate_id": 99, "kind": "wood"}),
		_event(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": _player, "island_id": 99, "previous_owner": -1}),
	] as Array[GameEvent])
	assert_eq(toasts.size(), 0)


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


func test_voyage_end_shows_a_banking_sum_cut_short() -> void:
	_state.tick = 10
	_plan([_event(BankingSystem.EVENT_ITEM_BANKED,
		{"captain_id": _player, "item": "gold", "amount": 4}, 10)] as Array[GameEvent])
	var toasts: Array[Dictionary] = _plan([_event(TimerSystem.EVENT_VOYAGE_ENDED, {}, 11)] as Array[GameEvent])
	assert_eq(toasts.size(), 1)
	assert_eq(toasts[0]["text"], "Banked 4 gold")


func test_voyage_end_without_banking_gives_no_toast() -> void:
	assert_true(_plan([_event(TimerSystem.EVENT_VOYAGE_ENDED, {})] as Array[GameEvent]).is_empty())


func _run_real(v: Voyage, ticks: int) -> Array[Dictionary]:
	var planner := ToastPlanner.new()
	var out: Array[Dictionary] = []
	for i: int in ticks:
		v.step()
		out.append_array(planner.plan(v.get_state(), v.drain_events(), 1))
	return out


func test_real_sim_a_wreck_emptied_by_salvage_still_gives_a_toast() -> void:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(5, 1), ["wood"] as Array[String], 2)] as Array[WreckSite]
	var v: Voyage = Voyage.create(m, 1, 60.0, [SLOOP] as Array[int])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	SimHelpers.order_work(v, ship, "wreck", 1)
	var toasts: Array[Dictionary] = _run_real(v, 70)
	assert_eq(v.get_state().wrecks.size(), 0, "the wreck was emptied and removed")
	assert_eq(toasts.size(), 1)
	assert_eq(toasts[0]["text"], "Salvaged: 2 gold, 1 wood")
	assert_eq(toasts[0]["tile"], ship.position)


func test_real_sim_a_banking_stop_gives_one_summed_toast() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(20, 5),
		[Vector2i(2, 2)] as Array[Vector2i], [SLOOP] as Array[int])
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.cargo.append_array(["wood", "fish", "wood"])
	ship.purse = 7
	var toasts: Array[Dictionary] = _run_real(v, 80)
	assert_eq(toasts.size(), 1)
	assert_eq(toasts[0]["text"], "Banked 7 gold, 2 wood, 1 fish")


func test_rejection_toast_sits_at_the_ship_the_event_names() -> void:
	var second := Ship.new()
	second.id = 77
	second.captain_id = _player
	second.position = Vector2(9.5, 4.5)
	_state.ships.append(second)
	var toasts: Array[Dictionary] = _plan([_event(CommandSystem.EVENT_ORDER_REJECTED,
		{"captain_id": _player, "ship_id": 77, "reason": "unreachable"})] as Array[GameEvent])
	assert_eq(toasts[0]["tile"], second.position)


func test_salvage_and_dig_toasts_sit_at_the_ship_the_event_names() -> void:
	var second := Ship.new()
	second.id = 77
	second.captain_id = _player
	second.position = Vector2(9.5, 4.5)
	_state.ships.append(second)
	var salvaged: Array[Dictionary] = _plan([_event(SalvageSystem.EVENT_WRECK_SALVAGED,
		{"captain_id": _player, "ship_id": 77, "gold": 2, "cargo": []})] as Array[GameEvent])
	assert_eq(salvaged[0]["tile"], second.position)
	var dug: Array[Dictionary] = _plan([_event(SalvageSystem.EVENT_TREASURE_DUG,
		{"captain_id": _player, "ship_id": 77, "gold": 5})] as Array[GameEvent])
	assert_eq(dug[0]["tile"], second.position)


func test_the_players_ship_bought_says_new_sloop_at_the_new_ship() -> void:
	var toasts: Array[Dictionary] = _plan([_event(ShipPurchase.EVENT_SHIP_BOUGHT,
		{"captain_id": _player, "ship_id": 5, "buyer_ship_id": 1, "island_id": 0,
			"price": 10, "cell": [6, 7]})] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "New sloop!")
	assert_eq(toasts[0]["tile"], Vector2(6.5, 7.5))


func test_a_rivals_ship_bought_gives_no_toast() -> void:
	var toasts: Array[Dictionary] = _plan([_event(ShipPurchase.EVENT_SHIP_BOUGHT,
		{"captain_id": _rival, "ship_id": 5, "cell": [6, 7]})] as Array[GameEvent])
	assert_eq(toasts.size(), 0)


func test_buy_rejections_have_readable_texts() -> void:
	assert_eq(ToastPlanner.rejected_text("not_enough_gold"), "Not enough gold")
	assert_eq(ToastPlanner.rejected_text("fleet_full"), "Fleet is full")
	assert_eq(ToastPlanner.rejected_text("not_at_own_harbour"), "Go to your harbour first")
	assert_eq(ToastPlanner.rejected_text("not_your_ship"), "That's not your ship")
	assert_eq(ToastPlanner.rejected_text("unreachable"), "Can't sail there")


func test_attack_rejections_have_readable_texts() -> void:
	assert_eq(ToastPlanner.rejected_text("not_visible"), "Target out of sight")
	assert_eq(ToastPlanner.rejected_text("no_target"), "Target is gone")
	assert_eq(ToastPlanner.rejected_text("own_ship"), "That's your ship")
	assert_eq(ToastPlanner.rejected_text("drenched"), "Ship is drenched")
	assert_eq(ToastPlanner.rejected_text("class_locked"), "Ship class locked")
	assert_eq(ToastPlanner.rejected_text("not_a_harbour_island"), "Not a harbour")


func test_an_unknown_reason_falls_back_to_the_sailing_text_outside_debug() -> void:
	assert_eq(ToastPlanner.rejected_text("brand_new_reason", "target"), "Can't sail there")


func test_debug_text_adds_the_command_and_reason_key() -> void:
	assert_eq(ToastPlanner.rejected_text("drenched", "target", true),
		"Ship is drenched [target / drenched]")


func test_debug_text_never_falls_back_to_the_sailing_text() -> void:
	assert_eq(ToastPlanner.rejected_text("brand_new_reason", "target", true),
		"rejected: target / brand_new_reason")


func test_a_rejection_toast_in_debug_mode_shows_the_key() -> void:
	_planner.debug_text = true
	var toasts: Array[Dictionary] = _plan([_event(CommandSystem.EVENT_ORDER_REJECTED,
		{"captain_id": _player, "ship_id": -1, "command": "target", "reason": "not_visible"})] as Array[GameEvent])
	assert_eq(toasts[0]["text"], "Target out of sight [target / not_visible]")
