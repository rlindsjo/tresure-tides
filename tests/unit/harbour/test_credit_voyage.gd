extends GutTest
## HarbourRules.credit_voyage (docs/specs/m5.md "Crediting a voyage").

const T0: int = 5000


## A result with the player (captain 1) and one rival.
func _result(gold: int, wood: int, fish: int, bonus: int) -> VoyageResult:
	var r := VoyageResult.new()
	r.rows.append({"captain_id": 1, "gold": gold, "wood": wood, "fish": fish, "bonus": bonus})
	r.rows.append({"captain_id": 2, "gold": 99, "wood": 99, "fish": 99, "bonus": 99})
	return r


func _credit(s: HarbourState, r: VoyageResult, serial: int, now: int = T0) -> String:
	return HarbourRules.credit_voyage(s, r, serial, now)


func test_credit_adds_player_row_with_bonus_paid_as_gold() -> void:
	var s := HarbourState.new_game()
	assert_eq(_credit(s, _result(12, 5, 3, 10), 1), "ok")
	assert_eq([s.gold, s.wood, s.fish], [20 + 12 + 10, 10 + 5, 3])
	assert_eq(s.last_credited_serial, 1)


func test_credit_uses_a_real_voyage_result() -> void:
	var r := VoyageResult.new()
	r.rows.append(VoyageResult._make_row(1, 10, 4, 6))
	r.rows.append(VoyageResult._make_row(2, 5, 0, 0))
	r._assign_places()
	var s := HarbourState.new_game()
	assert_eq(_credit(s, r, 1), "ok")
	# Value 20, place 1, bonus 50 % = 10.
	assert_eq([s.gold, s.wood, s.fish], [20 + 10 + 10, 14, 6])


func test_credit_pays_slot_0_of_a_real_voyage() -> void:
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(14, 14, 3, 300.0, sloops)
	var player: Captain = voyage.get_state().captain_for_slot(0)
	player.banked_gold = 10
	player.banked_wood = 4
	player.banked_fish = 6
	var s := HarbourState.new_game()
	assert_eq(_credit(s, VoyageResult.from_state(voyage.get_state()), 1), "ok")
	# Value 20, place 1, bonus 50 % = 10, paid as gold.
	assert_eq([s.gold, s.wood, s.fish], [20 + 10 + 10, 10 + 4, 6])


func test_same_serial_is_already_credited_and_changes_nothing() -> void:
	var s := HarbourState.new_game()
	assert_eq(_credit(s, _result(12, 5, 3, 10), 4), "ok")
	var before: Dictionary = s.to_dict()
	assert_eq(_credit(s, _result(12, 5, 3, 10), 4), "already_credited")
	assert_eq(s.to_dict(), before)


func test_lower_serial_is_already_credited() -> void:
	var s := HarbourState.new_game()
	assert_eq(_credit(s, _result(1, 1, 1, 0), 4), "ok")
	var before: Dictionary = s.to_dict()
	assert_eq(_credit(s, _result(50, 50, 50, 50), 3), "already_credited")
	assert_eq(_credit(s, _result(50, 50, 50, 50), 0), "already_credited")
	assert_eq(s.to_dict(), before)


func test_serial_zero_on_new_game_is_already_credited() -> void:
	var s := HarbourState.new_game()
	assert_eq(_credit(s, _result(1, 1, 1, 0), 0), "already_credited")


func test_credit_clamps_at_resource_max() -> void:
	var s := HarbourState.new_game()
	s.gold = BuildingData.RESOURCE_MAX - 5
	s.fish = BuildingData.RESOURCE_MAX
	assert_eq(_credit(s, _result(4, 0, 7, 4), 1), "ok")
	assert_eq([s.gold, s.fish], [BuildingData.RESOURCE_MAX, BuildingData.RESOURCE_MAX])


func test_credit_advances_the_state_first() -> void:
	var s := HarbourState.new_game()
	s.gold = 100
	s.wood = 100
	assert_eq(HarbourRules.build(s, BuildCommand.make("shipyard", 1, T0)), "ok")
	assert_eq(_credit(s, _result(0, 0, 0, 0), 1, T0 + 30), "ok")
	assert_eq([s.last_seen, s.level_of("shipyard")], [T0 + 30, 1])


func test_result_without_player_row_is_rejected() -> void:
	var r := VoyageResult.new()
	r.rows.append({"captain_id": 2, "gold": 9, "wood": 9, "fish": 9, "bonus": 9})
	var s := HarbourState.new_game()
	assert_eq(_credit(s, r, 1), "no_player_row")
	assert_eq([s.gold, s.last_credited_serial], [20, 0])
