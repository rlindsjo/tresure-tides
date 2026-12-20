extends GutTest
## Each harbour bonus changes the player's voyage (captain slot 0, id 1) and
## leaves the AI rival (slot 1, id 2) unchanged (docs/specs/m5.md "Effects on a voyage").

const SLOOP: int = ShipClass.Kind.SLOOP
const PLAYER: int = 1
const RIVAL: int = 2


func _with(values: Dictionary) -> Dictionary:
	var d: Dictionary = VoyageBonuses.defaults()
	d.merge(values, true)
	return d


func _create(m: SeaMap, bonuses: Dictionary, seconds: float = 100.0) -> Voyage:
	var v: Voyage = Voyage.create(m, 1, seconds, [SLOOP, SLOOP] as Array[int], null, bonuses)
	assert_not_null(v)
	return SimHelpers.quiet(v)


func _first_tick(events: Array[GameEvent], type: String, captain_id: int) -> int:
	for e: GameEvent in SimHelpers.of_type(events, type):
		if e.data["captain_id"] == captain_id:
			return e.tick
	return -1


# --- vision (lighthouse) ---

## 30x12 sea, homes at (0,0) and (29,11); ships moved mid-sea, 10 tiles apart.
func _vision_voyage(bonus: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 12),
		[Vector2i(0, 0), Vector2i(29, 11)] as Array[Vector2i])
	var v: Voyage = _create(m, _with({"vision_bonus": bonus}))
	SimHelpers.put(v, PLAYER, Vector2i(10, 5))
	SimHelpers.put(v, RIVAL, Vector2i(20, 5))
	return v


func _revealed(v: Voyage, captain_id: int) -> int:
	var n: int = 0
	for b: int in v.get_state().get_captain(captain_id).fog:
		n += b
	return n


func test_vision_bonus_widens_the_players_start_fog_only() -> void:
	var base: Voyage = _vision_voyage(0)
	var wide: Voyage = _vision_voyage(2)
	assert_gt(_revealed(wide, PLAYER), _revealed(base, PLAYER))
	assert_eq(_revealed(wide, RIVAL), _revealed(base, RIVAL))


func test_vision_bonus_reveals_and_sees_further_each_tick() -> void:
	for bonus: int in [0, 1, 2]:
		var v: Voyage = _vision_voyage(bonus)
		v.step()
		var s: VoyageState = v.get_state()
		var player_ship: Vector2 = s.first_ship_of(PLAYER).position
		var rival_ship: Vector2 = s.first_ship_of(RIVAL).position
		var reach: float = FogSystem.VISION_RADIUS + float(bonus)
		# 7 tiles east: only the +2 bonus (7.5) reaches it; 6 tiles: +1 and +2.
		for dist: int in [6, 7]:
			var expect: bool = float(dist) <= reach
			assert_eq(Visibility.can_see(s, PLAYER, player_ship + Vector2(dist, 0)), expect,
				"bonus %d sees %d tiles" % [bonus, dist])
			assert_eq(Visibility.is_revealed(s, PLAYER, Vector2i(10 + dist, 5)), expect,
				"bonus %d reveals %d tiles" % [bonus, dist])
			assert_false(Visibility.can_see(s, RIVAL, rival_ship - Vector2(dist, 0)),
				"rival unaffected at %d" % dist)
			assert_false(Visibility.is_revealed(s, RIVAL, Vector2i(20 - dist, 5)))


func test_inside_a_fog_bank_the_bonus_does_not_help() -> void:
	var v: Voyage = _vision_voyage(2)
	var s: VoyageState = v.get_state()
	var ev := VoyageEvent.new()
	ev.kind = VoyageEvent.KIND_FOG_BANK
	ev.phase = VoyageEvent.PHASE_ACTIVE
	ev.start_tick = 0
	ev.end_tick = 10000
	ev.params = {"cell": Vector2i(10, 5)}
	s.event = ev
	var ship: Vector2 = s.first_ship_of(PLAYER).position
	assert_eq(FogBank.apothem_for(s, ship, PLAYER), SimConstants.FOG_BANK_VISION)


# --- trade fee (dock) ---

## 40x10 sea, homes at (0,5) and (39,5); harbour island 1 with its dock at (20,5).
func _trade_voyage(fee: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 10),
		[Vector2i(0, 5), Vector2i(39, 5)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(20, 4), Vector2i(20, 5))] as Array[IslandSite]
	return _create(m, _with({"trade_fee_percent": fee}), 200.0)


func _add_merchant(v: Voyage, pos: Vector2, cargo_count: int) -> Merchant:
	var s: VoyageState = v.get_state()
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = pos
	for i: int in cargo_count:
		m.cargo.append("wood")
	var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), pos)
	m.port_key = choice["port"].key
	m.path = choice["path"]
	s.merchants.append(m)
	return m


## Payouts by captain id after the voyage's merchants traded.
func _payouts(v: Voyage) -> Dictionary:
	var out: Dictionary = {}
	for e: GameEvent in SimHelpers.of_type(SimHelpers.run_events(v, 120),
			MerchantSystem.EVENT_MERCHANT_TRADED):
		out[e.data["captain_id"]] = int(out.get(e.data["captain_id"], 0)) + int(e.data["payout"])
	return out


func test_trade_fee_scales_the_players_home_payout_rounded_down() -> void:
	var expected: Dictionary = {100: 6, 125: 7, 150: 9}
	for fee: int in expected:
		var v: Voyage = _trade_voyage(fee)
		_add_merchant(v, Vector2(1.5, 5.5), 6)
		_add_merchant(v, Vector2(37.5, 5.5), 6)
		var paid: Dictionary = _payouts(v)
		assert_eq(paid.get(PLAYER, 0), expected[fee], "fee %d" % fee)
		assert_eq(paid.get(RIVAL, 0), 6, "rival paid in full, fee %d" % fee)
		assert_eq(v.get_state().get_captain(PLAYER).banked_gold, expected[fee])


func test_trade_fee_scales_the_half_payout_at_a_claimed_island() -> void:
	var v: Voyage = _trade_voyage(150)
	v.get_state().claims[0].owner = PLAYER
	v.get_state().claims[0].next_income_tick = 1000000
	var m: Merchant = _add_merchant(v, Vector2(20.5, 5.5), 7)
	assert_eq(m.port_key, "island:1")
	assert_eq(_payouts(v).get(PLAYER, 0), 7 / 2 * 150 / 100)


func test_trade_fee_sets_the_players_dock_level_for_merchants() -> void:
	var expected: Dictionary = {100: 1, 125: 2, 150: 3}
	for fee: int in expected:
		var s: VoyageState = _trade_voyage(fee).get_state()
		assert_eq(Ports.dock_level(s, PLAYER), expected[fee])
		assert_eq(Ports.dock_level(s, RIVAL), 1)


func test_a_better_dock_draws_a_merchant_from_midway() -> void:
	# Exactly midway the ports tie and the lower key wins; any player fee above 100 wins it.
	for fee: int in [100, 125]:
		var s: VoyageState = _trade_voyage(fee).get_state()
		var choice: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(20.0, 5.5))
		assert_eq(choice["port"].key, "home:%d" % PLAYER)
		var off_centre: Dictionary = Ports.choose(s, NavGrid.new(s.map), Vector2(22.0, 5.5))
		assert_eq(off_centre["port"].key, "home:%d" % (PLAYER if fee == 125 else RIVAL),
			"fee %d" % fee)


# --- home-dock cleaning (dock) ---

func _clean_voyage(clean_ticks: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[Vector2i(0, 1), Vector2i(11, 1)] as Array[Vector2i])
	var v: Voyage = _create(m, _with({"clean_ticks": clean_ticks}))
	for ship: Ship in v.get_state().ships:
		ship.paint_coverage = 100
		for i: int in 20:
			ship.paint_layers.append(3 - ship.captain_id)
	return v


func test_dock_clean_time_for_the_player_only() -> void:
	for clean_ticks: int in [60, 40, 20]:
		var v: Voyage = _clean_voyage(clean_ticks)
		var s: VoyageState = v.get_state()
		SimHelpers.step_n(v, clean_ticks - 1)
		assert_eq(s.first_ship_of(PLAYER).paint_coverage, 5, "clean %d" % clean_ticks)
		v.step()
		assert_eq(s.first_ship_of(PLAYER).paint_coverage, 0, "clean %d" % clean_ticks)
		assert_eq(s.first_ship_of(RIVAL).paint_coverage, 100 - clean_ticks / 3 * 5,
			"rival cleans 5 per 3 ticks")


# --- tavern: reload ---

func _duel(reload_percent: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(40, 5),
		[Vector2i(0, 2), Vector2i(39, 2)] as Array[Vector2i])
	var v: Voyage = _create(m, _with({"reload_percent": reload_percent}))
	var a: Ship = v.get_state().first_ship_of(PLAYER)
	var b: Ship = v.get_state().first_ship_of(RIVAL)
	a.position = Vector2(15.5, 2.5)
	b.position = Vector2(20.5, 2.5)
	a.target_kind = TargetCommand.KIND_SHIP
	a.target_id = b.id
	b.target_kind = TargetCommand.KIND_SHIP
	b.target_id = a.id
	return v


func test_tavern_reload_percent_for_the_player_only() -> void:
	var expected: Dictionary = {100: 40, 90: 36, 80: 32, 70: 28}
	for percent: int in expected:
		var v: Voyage = _duel(percent)
		var events: Array[GameEvent] = SimHelpers.run_events(v, 2 * int(expected[percent]) + 1)
		var player_ticks: Array = []
		var rival_ticks: Array = []
		for e: GameEvent in SimHelpers.of_type(events, CannonSystem.EVENT_SHOT_FIRED):
			(player_ticks if e.data["captain_id"] == PLAYER else rival_ticks).append(e.tick)
		var r: int = expected[percent]
		assert_eq(player_ticks.slice(0, 3), [0, r, 2 * r], "reload %d" % percent)
		assert_eq(rival_ticks.slice(0, 2), [0, 40], "rival reload %d" % percent)


# --- tavern: salvage and claim ---

## 12x3 sea, homes at (0,0) and (0,2). Wrecks 1 at (5,1) and 2 at (9,1); harbour
## islands 1 (dock (5,1)) and 2 (dock (9,1)) sit north of them.
func _work_voyage(bonuses: Dictionary) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[Vector2i(0, 0), Vector2i(0, 2)] as Array[Vector2i])
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(5, 1), ["wood"] as Array[String]),
		SimHelpers.wreck_site(2, Vector2i(9, 1), ["wood"] as Array[String])] as Array[WreckSite]
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 0), Vector2i(5, 2)),
		SimHelpers.harbour(2, Vector2i(9, 0), Vector2i(9, 2))] as Array[IslandSite]
	return _create(m, _with(bonuses))


func test_tavern_salvage_percent_for_the_player_only() -> void:
	var expected: Dictionary = {100: 60, 85: 51, 70: 42, 55: 33}
	for percent: int in expected:
		var v: Voyage = _work_voyage({"salvage_percent": percent})
		SimHelpers.order_work(v, SimHelpers.put(v, PLAYER, Vector2i(5, 1)), "wreck", 1)
		SimHelpers.order_work(v, SimHelpers.put(v, RIVAL, Vector2i(9, 1)), "wreck", 2)
		var events: Array[GameEvent] = SimHelpers.run_events(v, 61)
		assert_eq(_first_tick(events, SalvageSystem.EVENT_WRECK_SALVAGED, PLAYER),
			int(expected[percent]) - 1, "salvage %d" % percent)
		assert_eq(_first_tick(events, SalvageSystem.EVENT_WRECK_SALVAGED, RIVAL), 59)


func test_tavern_claim_percent_for_the_player_only() -> void:
	var expected: Dictionary = {100: 60, 85: 51, 70: 42, 55: 33}
	for percent: int in expected:
		var v: Voyage = _work_voyage({"claim_percent": percent})
		SimHelpers.put(v, PLAYER, Vector2i(5, 2))
		SimHelpers.put(v, RIVAL, Vector2i(9, 2))
		v.submit(SimHelpers.claim(v, PLAYER, 0, 1))
		v.submit(SimHelpers.claim(v, RIVAL, 0, 2))
		var events: Array[GameEvent] = SimHelpers.run_events(v, 61)
		assert_eq(_first_tick(events, ClaimSystem.EVENT_ISLAND_CLAIMED, PLAYER),
			int(expected[percent]) - 1, "claim %d" % percent)
		assert_eq(_first_tick(events, ClaimSystem.EVENT_ISLAND_CLAIMED, RIVAL), 59)


# --- start map piece (map maker) ---

## Spots 1 (access (3,2)) and 2 (access (10,2)); the player's home is (0,2).
## The rocks are two rows above the access cells so those stay outside the shore buffer.
func _map_piece_voyage(pieces: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 5),
		[Vector2i(0, 2), Vector2i(11, 2)] as Array[Vector2i])
	m.set_kind(Vector2i(3, 0), TileKind.Kind.ROCK)
	m.set_kind(Vector2i(10, 0), TileKind.Kind.ROCK)
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(3, 0), Vector2i(3, 2)),
		SimHelpers.treasure_site(2, Vector2i(10, 0), Vector2i(10, 2))] as Array[TreasureSite]
	return _create(m, _with({"start_map_pieces": pieces}))


func test_start_map_piece_reveals_the_spot_nearest_the_players_home() -> void:
	var v: Voyage = _map_piece_voyage(1)
	var s: VoyageState = v.get_state()
	assert_eq(s.get_captain(PLAYER).known_treasure, [1] as Array[int])
	assert_eq(s.get_captain(RIVAL).known_treasure, [] as Array[int])
	var revealed: Array[GameEvent] = SimHelpers.of_type(v.drain_events(),
		TreasureReveal.EVENT_TREASURE_REVEALED)
	assert_eq(revealed.size(), 1)
	assert_eq([revealed[0].tick, revealed[0].data["captain_id"], revealed[0].data["spot_id"]],
		[0, PLAYER, 1])


func test_no_start_map_piece_reveals_nothing() -> void:
	var v: Voyage = _map_piece_voyage(0)
	assert_eq(v.get_state().get_captain(PLAYER).known_treasure, [] as Array[int])
	assert_true(v.drain_events().is_empty())


# --- buyable classes (shipyard) ---

const DOCK_1: Vector2i = Vector2i(5, 8)
const DOCK_2: Vector2i = Vector2i(9, 8)


## 12x12 sea, homes (0,0) and (0,11); island 1 (dock DOCK_1) is the player's,
## island 2 (dock DOCK_2) the rival's; each ship stopped on its own island's dock.
func _shop(classes: Array, purse: int) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[Vector2i(0, 0), Vector2i(0, 11)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), DOCK_1),
		SimHelpers.harbour(2, Vector2i(9, 10), DOCK_2)] as Array[IslandSite]
	var v: Voyage = _create(m, _with({"buyable_classes": classes}))
	var s: VoyageState = v.get_state()
	s.get_claim(1).owner = PLAYER
	s.get_claim(2).owner = RIVAL
	SimHelpers.put(v, PLAYER, DOCK_1).purse = purse
	SimHelpers.put(v, RIVAL, DOCK_2).purse = purse
	return v


func _buy(v: Voyage, captain_id: int, ship_class: String) -> Array[GameEvent]:
	var c := BuyShipCommand.new()
	c.captain_id = captain_id
	c.ship_id = SimHelpers.ship_id_of(v, captain_id)
	c.tick = v.get_state().tick
	c.ship_class = ship_class
	assert_true(v.submit(c))
	return SimHelpers.run_events(v, 1)


func _rejections(events: Array[GameEvent]) -> Array:
	var out: Array = []
	for e: GameEvent in SimHelpers.of_type(events, CommandSystem.EVENT_ORDER_REJECTED):
		out.append(e.data["reason"])
	return out


func test_without_a_shipyard_only_sloops_can_be_bought() -> void:
	for kind: String in ["brigantine", "galleon", "raft"]:
		var v: Voyage = _shop(["sloop"], 100)
		assert_eq(_rejections(_buy(v, PLAYER, kind)), [ShipPurchase.REASON_CLASS_LOCKED], kind)
		assert_eq(v.get_state().ships_of(PLAYER).size(), 1)
		assert_eq(v.get_state().first_ship_of(PLAYER).purse, 100)
	var ok: Voyage = _shop(["sloop"], 10)
	var bought: Array[GameEvent] = SimHelpers.of_type(_buy(ok, PLAYER, "sloop"),
		ShipPurchase.EVENT_SHIP_BOUGHT)
	assert_eq(bought.size(), 1)
	assert_eq(bought[0].data["price"], 10)


func test_shipyard_two_unlocks_the_brigantine_for_25_gold() -> void:
	var v: Voyage = _shop(["sloop", "brigantine"], 25)
	var bought: Array[GameEvent] = SimHelpers.of_type(_buy(v, PLAYER, "brigantine"),
		ShipPurchase.EVENT_SHIP_BOUGHT)
	assert_eq(bought.size(), 1)
	assert_eq(bought[0].data["price"], 25)
	var ships: Array[Ship] = v.get_state().ships_of(PLAYER)
	assert_eq(ships.size(), 2)
	assert_eq(ships[1].ship_class, ShipClass.Kind.BRIGANTINE)
	assert_eq(ships[0].purse, 0)
	var locked: Voyage = _shop(["sloop", "brigantine"], 100)
	assert_eq(_rejections(_buy(locked, PLAYER, "galleon")), [ShipPurchase.REASON_CLASS_LOCKED])


func test_shipyard_three_unlocks_the_galleon_for_45_gold() -> void:
	var short: Voyage = _shop(["sloop", "brigantine", "galleon"], 44)
	assert_eq(_rejections(_buy(short, PLAYER, "galleon")), [ShipPurchase.REASON_NOT_ENOUGH_GOLD])
	var v: Voyage = _shop(["sloop", "brigantine", "galleon"], 45)
	assert_eq(SimHelpers.of_type(_buy(v, PLAYER, "galleon"),
		ShipPurchase.EVENT_SHIP_BOUGHT)[0].data["price"], 45)
	assert_eq(v.get_state().ships_of(PLAYER)[1].ship_class, ShipClass.Kind.GALLEON)
	assert_eq(v.get_state().first_ship_of(PLAYER).purse, 0)


func test_the_rival_cannot_buy_the_players_unlocked_classes() -> void:
	var v: Voyage = _shop(["sloop", "brigantine", "galleon"], 100)
	assert_eq(_rejections(_buy(v, RIVAL, "galleon")), [ShipPurchase.REASON_CLASS_LOCKED])
	assert_eq(_rejections(_buy(v, RIVAL, "brigantine")), [ShipPurchase.REASON_CLASS_LOCKED])
	assert_eq(v.get_state().ships_of(RIVAL).size(), 1)


func test_class_check_comes_after_the_harbour_check() -> void:
	var v: Voyage = _shop(["sloop"], 100)
	SimHelpers.put(v, PLAYER, Vector2i(3, 3))
	assert_eq(ShipPurchase.can_buy(v.get_state(), SimHelpers.ship_id_of(v, PLAYER), "galleon"),
		ShipPurchase.REASON_NOT_AT_HARBOUR)


func test_buy_command_round_trips_its_class_and_sloop_writes_no_key() -> void:
	var c := BuyShipCommand.new()
	c.captain_id = 1
	c.ship_id = 3
	assert_false(c.to_dict().has("ship_class"))
	assert_eq((Command.from_dict(c.to_dict()) as BuyShipCommand).ship_class, "sloop")
	c.ship_class = "galleon"
	var back: Command = Command.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq((back as BuyShipCommand).ship_class, "galleon")
	for bad: Variant in [3, "", null]:
		var d: Dictionary = c.to_dict()
		d["ship_class"] = bad
		assert_null(Command.from_dict(d), str(bad))
