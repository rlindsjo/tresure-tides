extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const DOCK: Vector2i = Vector2i(5, 8)


## Captain 1 owns harbour island 1 (dock DOCK); its ship stands on the dock with 10 gold.
func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 12),
		[Vector2i(0, 0), Vector2i(0, 11)] as Array[Vector2i])
	m.islands = [SimHelpers.harbour(1, Vector2i(5, 10), DOCK)] as Array[IslandSite]
	var v: Voyage = Voyage.create(m, 1, 100.0, [SLOOP, SLOOP] as Array[int])
	v.get_state().get_claim(1).owner = 1
	var ship: Ship = v.get_state().first_ship_of(1)
	ship.position = Vector2(DOCK) + Vector2(0.5, 0.5)
	ship.purse = FleetRules.SHIP_PRICE
	return v


func test_text_comes_from_the_fleet_rules() -> void:
	assert_eq(BuyButtonState.text(), "Buy sloop (%d gold)" % FleetRules.SHIP_PRICE)


func test_hidden_away_from_an_own_harbour() -> void:
	var state: VoyageState = _voyage().get_state()
	var ship: Ship = state.first_ship_of(1)
	ship.position = Vector2(1.5, 1.5)
	assert_false(BuyButtonState.of(state, ship.id)["visible"])


func test_hidden_at_a_rivals_or_unclaimed_island() -> void:
	var state: VoyageState = _voyage().get_state()
	state.get_claim(1).owner = 2
	assert_false(BuyButtonState.of(state, state.first_ship_of(1).id)["visible"])
	state.get_claim(1).owner = -1
	assert_false(BuyButtonState.of(state, state.first_ship_of(1).id)["visible"])


func test_hidden_for_an_unknown_ship() -> void:
	assert_false(BuyButtonState.of(_voyage().get_state(), 999)["visible"])


func test_enabled_with_enough_gold_and_no_caption() -> void:
	var state: VoyageState = _voyage().get_state()
	var info: Dictionary = BuyButtonState.of(state, state.first_ship_of(1).id)
	assert_true(info["visible"])
	assert_true(info["enabled"])
	assert_eq(info["caption"], "")


func test_disabled_with_a_caption_when_gold_is_short() -> void:
	var state: VoyageState = _voyage().get_state()
	var ship: Ship = state.first_ship_of(1)
	ship.purse = FleetRules.SHIP_PRICE - 1
	var info: Dictionary = BuyButtonState.of(state, ship.id)
	assert_true(info["visible"])
	assert_false(info["enabled"])
	assert_string_contains(info["caption"], str(FleetRules.SHIP_PRICE))


func test_disabled_when_the_fleet_is_full() -> void:
	var state: VoyageState = _voyage().get_state()
	for i: int in FleetRules.MAX_SHIPS - 1:
		var extra := Ship.new()
		extra.id = state.ids.allocate()
		extra.captain_id = 1
		extra.ship_class = SLOOP
		state.ships.append(extra)
	var info: Dictionary = BuyButtonState.of(state, state.first_ship_of(1).id)
	assert_false(info["enabled"])
	assert_eq(info["caption"], "Fleet is full")


func test_disabled_while_the_ship_is_moving() -> void:
	var state: VoyageState = _voyage().get_state()
	var ship: Ship = state.first_ship_of(1)
	ship.path = [Vector2i(6, 8)] as Array[Vector2i]
	var info: Dictionary = BuyButtonState.of(state, ship.id)
	assert_true(info["visible"])
	assert_false(info["enabled"])
	assert_eq(info["caption"], "Stop the ship first")


func test_unknown_reason_gets_a_generic_caption() -> void:
	assert_ne(BuyButtonState.caption_for("whatever"), "")


func _unlock(state: VoyageState, classes: Array) -> void:
	state.bonuses[VoyageBonuses.BUYABLE_CLASSES] = classes


func test_a_locked_class_is_hidden() -> void:
	var state: VoyageState = _voyage().get_state()
	var id: int = state.first_ship_of(1).id
	for ship_class: String in ["brigantine", "galleon"]:
		assert_false(BuyButtonState.of(state, id, ship_class)["visible"])


func test_an_unlocked_class_uses_its_own_price() -> void:
	var state: VoyageState = _voyage().get_state()
	_unlock(state, ["sloop", "brigantine", "galleon"])
	var ship: Ship = state.first_ship_of(1)
	ship.purse = 25
	var brig: Dictionary = BuyButtonState.of(state, ship.id, "brigantine")
	assert_eq([brig["visible"], brig["enabled"], brig["text"], brig["caption"]],
		[true, true, "Buy brigantine (25 gold)", ""])
	var galleon: Dictionary = BuyButtonState.of(state, ship.id, "galleon")
	assert_eq([galleon["visible"], galleon["enabled"], galleon["text"], galleon["caption"]],
		[true, false, "Buy galleon (45 gold)", "Need 45 gold on board"])


func test_an_unlocked_class_is_hidden_away_from_an_own_harbour() -> void:
	var state: VoyageState = _voyage().get_state()
	_unlock(state, ["sloop", "brigantine"])
	var ship: Ship = state.first_ship_of(1)
	ship.position = Vector2(1.5, 1.5)
	assert_false(BuyButtonState.of(state, ship.id, "brigantine")["visible"])
