extends GutTest

const ME: int = 1
const RIVAL: int = 2
const OTHER: int = 3
const MY_SHIP: int = 10
const RIVAL_SHIP: int = 20

var _state: VoyageState


func before_each() -> void:
	_state = VoyageState.new()
	for pair: Array in [[MY_SHIP, ME], [RIVAL_SHIP, RIVAL]]:
		var ship := Ship.new()
		ship.id = pair[0]
		ship.captain_id = pair[1]
		_state.ships.append(ship)


func _event(type: String, data: Dictionary) -> GameEvent:
	return GameEvent.make(type, 1, data)


func _cues(type: String, data: Dictionary) -> Array[String]:
	return AudioCueMap.cues_for([_event(type, data)] as Array[GameEvent], _state, ME)


func _shot(shooter: int, kind: String, target: int) -> Array[String]:
	return _cues(CannonSystem.EVENT_SHOT_FIRED,
		{"captain_id": shooter, "target_kind": kind, "target_id": target})


func test_no_events_give_no_cues() -> void:
	assert_eq(AudioCueMap.cues_for([] as Array[GameEvent], _state, ME), [] as Array[String])


func test_the_players_shot_gives_cannon() -> void:
	assert_eq(_shot(ME, TargetCommand.KIND_SHIP, RIVAL_SHIP), [AudioCue.CANNON] as Array[String])


func test_the_players_shot_at_a_merchant_gives_cannon() -> void:
	assert_eq(_shot(ME, TargetCommand.KIND_MERCHANT, 1), [AudioCue.CANNON] as Array[String])


func test_a_shot_at_a_player_ship_gives_cannon() -> void:
	assert_eq(_shot(RIVAL, TargetCommand.KIND_SHIP, MY_SHIP), [AudioCue.CANNON] as Array[String])


func test_a_shot_between_other_captains_gives_nothing() -> void:
	assert_eq(_shot(OTHER, TargetCommand.KIND_SHIP, RIVAL_SHIP), [] as Array[String])


func test_a_rivals_shot_at_a_merchant_with_a_player_ships_id_gives_nothing() -> void:
	assert_eq(_shot(RIVAL, TargetCommand.KIND_MERCHANT, MY_SHIP), [] as Array[String])


func test_a_rivals_shot_at_a_missing_ship_gives_nothing() -> void:
	assert_eq(_shot(RIVAL, TargetCommand.KIND_SHIP, 999), [] as Array[String])


func test_a_hit_on_a_player_ship_gives_hit() -> void:
	assert_eq(_cues(CannonSystem.EVENT_SHIP_HIT, {"captain_id": ME, "shooter_captain_id": RIVAL}),
		[AudioCue.HIT] as Array[String])


func test_a_hit_by_the_player_gives_hit() -> void:
	assert_eq(_cues(CannonSystem.EVENT_SHIP_HIT, {"captain_id": RIVAL, "shooter_captain_id": ME}),
		[AudioCue.HIT] as Array[String])


func test_a_hit_between_other_captains_gives_nothing() -> void:
	assert_eq(_cues(CannonSystem.EVENT_SHIP_HIT, {"captain_id": RIVAL, "shooter_captain_id": OTHER}),
		[] as Array[String])


func test_a_player_ship_drenched_gives_drench() -> void:
	assert_eq(_cues(PaintRules.EVENT_SHIP_DRENCHED, {"captain_id": ME, "shooter_captain_id": RIVAL}),
		[AudioCue.DRENCH] as Array[String])


func test_a_ship_drenched_by_the_player_gives_drench() -> void:
	assert_eq(_cues(PaintRules.EVENT_SHIP_DRENCHED, {"captain_id": RIVAL, "shooter_captain_id": ME}),
		[AudioCue.DRENCH] as Array[String])


func test_a_drenching_between_other_captains_gives_nothing() -> void:
	assert_eq(_cues(PaintRules.EVENT_SHIP_DRENCHED, {"captain_id": RIVAL, "shooter_captain_id": OTHER}),
		[] as Array[String])


func test_a_merchant_hit_by_the_player_gives_hit() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_HIT, {"captain_id": ME}),
		[AudioCue.HIT] as Array[String])


func test_a_merchant_hit_by_a_rival_gives_nothing() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_HIT, {"captain_id": RIVAL}), [] as Array[String])


func test_a_merchant_drenched_by_the_player_gives_drench() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_DRENCHED, {"captain_id": ME}),
		[AudioCue.DRENCH] as Array[String])


func test_a_merchant_drenched_by_a_rival_gives_nothing() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_DRENCHED, {"captain_id": RIVAL}),
		[] as Array[String])


func test_the_player_banking_gives_bank() -> void:
	assert_eq(_cues(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": ME}),
		[AudioCue.BANK] as Array[String])


func test_a_rival_banking_gives_nothing() -> void:
	assert_eq(_cues(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": RIVAL}), [] as Array[String])


func test_the_player_claiming_gives_claim() -> void:
	assert_eq(_cues(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": ME}),
		[AudioCue.CLAIM] as Array[String])


func test_a_rival_taking_the_players_island_gives_nothing() -> void:
	assert_eq(_cues(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": RIVAL, "previous_owner": ME}),
		[] as Array[String])


func test_the_player_being_paid_by_a_merchant_gives_merchant_trade() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_TRADED, {"captain_id": ME, "payout": 3}),
		[AudioCue.MERCHANT_TRADE] as Array[String])


func test_a_trade_that_pays_nothing_gives_nothing() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_TRADED, {"captain_id": ME, "payout": 0}),
		[] as Array[String])


func test_a_rival_being_paid_gives_nothing() -> void:
	assert_eq(_cues(MerchantSystem.EVENT_MERCHANT_TRADED, {"captain_id": RIVAL, "payout": 3}),
		[] as Array[String])


func test_events_without_a_cue_give_nothing() -> void:
	assert_eq(_cues(CannonSystem.EVENT_SHOT_MISSED, {"captain_id": ME}), [] as Array[String])
	assert_eq(_cues(BankingSystem.EVENT_BANKING_DONE, {"captain_id": ME}), [] as Array[String])


func test_a_cue_appears_once_however_many_events_ask_for_it() -> void:
	var events: Array[GameEvent] = [
		_event(CannonSystem.EVENT_SHIP_HIT, {"captain_id": ME, "shooter_captain_id": RIVAL}),
		_event(CannonSystem.EVENT_SHIP_HIT, {"captain_id": ME, "shooter_captain_id": RIVAL}),
		_event(MerchantSystem.EVENT_MERCHANT_HIT, {"captain_id": ME}),
	]
	assert_eq(AudioCueMap.cues_for(events, _state, ME), [AudioCue.HIT] as Array[String])


func test_cue_order_does_not_depend_on_event_order() -> void:
	var events: Array[GameEvent] = [
		_event(MerchantSystem.EVENT_MERCHANT_TRADED, {"captain_id": ME, "payout": 1}),
		_event(ClaimSystem.EVENT_ISLAND_CLAIMED, {"captain_id": ME}),
		_event(BankingSystem.EVENT_ITEM_BANKED, {"captain_id": ME}),
		_event(PaintRules.EVENT_SHIP_DRENCHED, {"captain_id": ME}),
		_event(CannonSystem.EVENT_SHIP_HIT, {"captain_id": ME}),
		_event(CannonSystem.EVENT_SHOT_FIRED, {"captain_id": ME}),
	]
	var expected: Array[String] = [AudioCue.CANNON, AudioCue.HIT, AudioCue.DRENCH, AudioCue.BANK,
		AudioCue.CLAIM, AudioCue.MERCHANT_TRADE]
	assert_eq(AudioCueMap.cues_for(events, _state, ME), expected)
	events.reverse()
	assert_eq(AudioCueMap.cues_for(events, _state, ME), expected)


func test_the_players_fish_pickup_gives_loot_fish() -> void:
	assert_eq(_cues(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": ME, "kind": "fish"}),
		[AudioCue.LOOT_FISH] as Array[String])


func test_the_players_wood_pickup_gives_loot_treasure() -> void:
	assert_eq(_cues(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": ME, "kind": "wood"}),
		[AudioCue.LOOT_TREASURE] as Array[String])


func test_the_players_dropped_crate_grab_gives_a_loot_cue() -> void:
	assert_eq(_cues(DroppedCrateSystem.EVENT_CRATE_GRABBED, {"captain_id": ME, "kind": "fish"}),
		[AudioCue.LOOT_FISH] as Array[String])


func test_another_captains_pickup_gives_nothing() -> void:
	assert_eq(_cues(CrateSystem.EVENT_CRATE_COLLECTED, {"captain_id": RIVAL, "kind": "fish"}),
		[] as Array[String])


func test_treasure_dug_and_wreck_salvaged_give_loot_treasure_for_the_player_only() -> void:
	for type: String in [SalvageSystem.EVENT_TREASURE_DUG, SalvageSystem.EVENT_WRECK_SALVAGED]:
		assert_eq(_cues(type, {"captain_id": ME}), [AudioCue.LOOT_TREASURE] as Array[String])
		assert_eq(_cues(type, {"captain_id": RIVAL}), [] as Array[String])


func test_bottle_collected_gives_bottle_for_the_player_only() -> void:
	assert_eq(_cues(BottleSystem.EVENT_BOTTLE_COLLECTED, {"captain_id": ME}),
		[AudioCue.BOTTLE] as Array[String])
	assert_eq(_cues(BottleSystem.EVENT_BOTTLE_COLLECTED, {"captain_id": OTHER}),
		[] as Array[String])
