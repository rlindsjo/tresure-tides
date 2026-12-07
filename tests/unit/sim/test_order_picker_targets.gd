extends GutTest
## OrderPicker.pick_all (M3-T15): tapping rivals, merchants and dropped crates.

const SLOOP: int = ShipClass.Kind.SLOOP
## Captain 1 (id 1) sails at (2.5, 6.5); vision there does not reach x = 18.
const OWN_POS: Vector2 = Vector2(2.5, 6.5)


## 24x14 open sea, three captains (ids 1, 2, 3), all fog revealed.
func _state() -> VoyageState:
	var docks: Array[Vector2i] = [Vector2i(1, 2), Vector2i(22, 12), Vector2i(22, 1)]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(24, 14), docks)
	var v: Voyage = Voyage.create(m, 1, 60.0, [SLOOP, SLOOP, SLOOP] as Array[int])
	var s: VoyageState = v.get_state()
	for c: Captain in s.captains:
		c.fog.fill(1)
	s.first_ship_of(1).position = OWN_POS
	return s


func _place(s: VoyageState, captain_id: int, pos: Vector2) -> Ship:
	var ship: Ship = s.first_ship_of(captain_id)
	ship.position = pos
	return ship


func _merchant(s: VoyageState, pos: Vector2) -> Merchant:
	var m := Merchant.new()
	m.id = s.next_merchant_id
	s.next_merchant_id += 1
	m.position = pos
	s.merchants.append(m)
	return m


func _all(s: VoyageState, world: Vector2) -> Array[Command]:
	return OrderPicker.pick_all(s, 1, s.first_ship_of(1).id, world)


func _has_target(cmds: Array[Command]) -> bool:
	for c: Command in cmds:
		if c is TargetCommand:
			return true
	return false


func test_tap_on_visible_rival_targets_then_approaches() -> void:
	var s: VoyageState = _state()
	var rival: Ship = _place(s, 2, Vector2(6.5, 6.5))
	var cmds: Array[Command] = _all(s, Vector2(6.6, 6.4))
	assert_eq(cmds.size(), 2)
	assert_true(cmds[0] is TargetCommand)
	assert_true(cmds[1] is SailToCommand)
	var t: TargetCommand = cmds[0]
	assert_eq(t.target_kind, TargetCommand.KIND_SHIP)
	assert_eq(t.target_id, rival.id)
	assert_eq(t.ship_id, s.first_ship_of(1).id)
	var sail: SailToCommand = cmds[1]
	# 4.5 tiles from the rival on our side (cell 2,6), inside cannon range.
	assert_eq(sail.target, Vector2i(2, 6))
	var spot := Vector2(sail.target) + Vector2(0.5, 0.5)
	assert_lt(spot.distance_to(rival.position), SimConstants.CANNON_RANGE_TILES)


func test_tap_on_merchant_targets_merchant() -> void:
	var s: VoyageState = _state()
	var m: Merchant = _merchant(s, Vector2(7.5, 6.5))
	var cmds: Array[Command] = _all(s, Vector2(7.5, 6.5))
	assert_eq(cmds.size(), 2)
	var t: TargetCommand = cmds[0]
	assert_eq(t.target_kind, TargetCommand.KIND_MERCHANT)
	assert_eq(t.target_id, m.id)
	assert_true(cmds[1] is SailToCommand)


func test_fleeing_merchant_is_not_targeted() -> void:
	var s: VoyageState = _state()
	var m: Merchant = _merchant(s, Vector2(7.5, 6.5))
	m.mode = Merchant.Mode.FLEEING
	var cmds: Array[Command] = _all(s, Vector2(7.5, 6.5))
	assert_false(_has_target(cmds))
	assert_eq(cmds.size(), 1)


func test_hidden_rival_is_not_tappable() -> void:
	var s: VoyageState = _state()
	_place(s, 2, Vector2(20.5, 6.5))
	assert_false(Visibility.can_see(s, 1, Vector2(20.5, 6.5)))
	assert_false(_has_target(_all(s, Vector2(20.5, 6.5))))


func test_hidden_merchant_is_not_tappable() -> void:
	var s: VoyageState = _state()
	_merchant(s, Vector2(20.5, 6.5))
	assert_false(_has_target(_all(s, Vector2(20.5, 6.5))))


func test_tap_outside_the_radius_does_not_target() -> void:
	var s: VoyageState = _state()
	_place(s, 2, Vector2(6.5, 6.5))
	assert_false(_has_target(_all(s, Vector2(6.5, 8.0))))


func test_own_ship_tap_is_not_targeted() -> void:
	var s: VoyageState = _state()
	assert_false(_has_target(_all(s, OWN_POS)))


func test_nearest_target_wins() -> void:
	var s: VoyageState = _state()
	_place(s, 2, Vector2(6.5, 6.5))
	var m: Merchant = _merchant(s, Vector2(6.9, 6.5))
	var t: TargetCommand = _all(s, Vector2(7.0, 6.5))[0]
	assert_eq(t.target_kind, TargetCommand.KIND_MERCHANT)
	assert_eq(t.target_id, m.id)


func test_dropped_crate_tap_sails_to_it() -> void:
	var s: VoyageState = _state()
	var d := DroppedCrate.new()
	d.id = 1
	d.position = Vector2(5.4, 6.6)
	s.dropped.append(d)
	var cmds: Array[Command] = _all(s, Vector2(5.5, 6.5))
	assert_eq(cmds.size(), 1)
	assert_true(cmds[0] is SailToCommand)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(5, 6))


func test_hidden_dropped_crate_is_ignored() -> void:
	var s: VoyageState = _state()
	var d := DroppedCrate.new()
	d.id = 1
	d.position = Vector2(20.5, 6.5)
	s.dropped.append(d)
	var cmds: Array[Command] = _all(s, Vector2(20.5, 6.5))
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(20, 6))


func test_plain_tap_falls_back_to_pick() -> void:
	var s: VoyageState = _state()
	var cmds: Array[Command] = _all(s, Vector2(12.5, 3.5))
	assert_eq(cmds.size(), 1)
	assert_eq((cmds[0] as SailToCommand).target, Vector2i(12, 3))


func test_another_captains_ship_gives_no_order() -> void:
	var s: VoyageState = _state()
	var other: Ship = s.first_ship_of(2)
	assert_eq(OrderPicker.pick_all(s, 1, other.id, Vector2(5, 5)).size(), 0)
