extends GutTest


func _state() -> VoyageState:
	var rows: Array[String] = SimHelpers.empty_sea(20, 5)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(1, 2), Vector2i(10, 2)] as Array[Vector2i],
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	return v.get_state()


func test_miss_gives_a_splash_at_the_landing_spot() -> void:
	var st: VoyageState = _state()
	var ev: Array[GameEvent] = [GameEvent.make(CannonSystem.EVENT_SHOT_MISSED, 5,
		{"captain_id": st.captains[0].id, "to": [4.5, 2.5]})]
	var fx: Array[Dictionary] = BattleEffects.plan(ev, st)
	assert_eq(fx.size(), 1)
	assert_eq(fx[0]["kind"], BattleEffects.KIND_SPLASH)
	assert_eq(fx[0]["pos"], Vector2(4.5, 2.5))
	assert_eq(fx[0]["slot"], st.captains[0].slot)


func test_ship_hit_gives_splash_and_mist_in_the_shooters_colour() -> void:
	var st: VoyageState = _state()
	var victim: Ship = st.ships[1]
	var ev: Array[GameEvent] = [GameEvent.make(CannonSystem.EVENT_SHIP_HIT, 5,
		{"ship_id": victim.id, "shooter_captain_id": st.captains[0].id})]
	var fx: Array[Dictionary] = BattleEffects.plan(ev, st)
	assert_eq(fx.size(), 2)
	assert_eq(fx[0]["kind"], BattleEffects.KIND_SPLASH)
	assert_eq(fx[1]["kind"], BattleEffects.KIND_MIST)
	assert_eq(fx[1]["pos"], victim.position)
	assert_eq(fx[1]["slot"], st.captains[0].slot)


func test_merchant_hit_and_unknown_things() -> void:
	var st: VoyageState = _state()
	var m := Merchant.new()
	m.id = 4
	m.position = Vector2(7, 2)
	st.merchants.append(m)
	var hit: Array[GameEvent] = [GameEvent.make(MerchantSystem.EVENT_MERCHANT_HIT, 3,
		{"merchant_id": 4, "captain_id": st.captains[0].id})]
	assert_eq(BattleEffects.plan(hit, st).size(), 2)
	var gone: Array[GameEvent] = [GameEvent.make(MerchantSystem.EVENT_MERCHANT_HIT, 3,
		{"merchant_id": 99, "captain_id": 1}),
		GameEvent.make(CannonSystem.EVENT_SHIP_HIT, 3, {"ship_id": 999}),
		GameEvent.make("something_else", 3, {})]
	assert_eq(BattleEffects.plan(gone, st).size(), 0)


func test_crate_fades_in_the_last_three_seconds() -> void:
	assert_eq(BattleEffects.crate_alpha(1000, 100), 1.0)
	assert_eq(BattleEffects.crate_alpha(1000, 940), 1.0)
	assert_almost_eq(BattleEffects.crate_alpha(1000, 970), 0.5, 0.0001)
	assert_eq(BattleEffects.crate_alpha(1000, 1000), 0.0)
	assert_eq(BattleEffects.crate_alpha(1000, 1100), 0.0)


func test_ball_position_follows_the_flight() -> void:
	var b := PaintBall.new()
	b.from = Vector2(0, 0)
	b.to = Vector2(10, 0)
	b.fire_tick = 10
	b.arrive_tick = 20
	assert_eq(BattleEffects.ball_position(b, 10.0), Vector2(0, 0))
	assert_eq(BattleEffects.ball_position(b, 15.0), Vector2(5, 0))
	assert_eq(BattleEffects.ball_position(b, 99.0), Vector2(10, 0))
	assert_eq(BattleEffects.ball_position(b, 0.0), Vector2(0, 0))
