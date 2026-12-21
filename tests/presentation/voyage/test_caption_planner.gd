extends GutTest


var _planner: CaptionPlanner


func before_each() -> void:
	_planner = CaptionPlanner.new()


func test_no_caption_before_anything_is_said() -> void:
	assert_eq(_planner.ship_ids(), [] as Array[int])
	assert_eq(_planner.text_for(1), "")
	assert_eq(_planner.alpha_for(1), 0.0)


func test_a_new_caption_has_its_text_at_full_opacity() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	assert_eq(_planner.text_for(1), "Ahoy!")
	assert_eq(_planner.alpha_for(1), 1.0)


func test_a_caption_stays_fully_opaque_through_the_hold() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(0.59)
	assert_eq(_planner.alpha_for(1), 1.0)


func test_a_caption_fades_linearly_after_the_hold() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(0.8)
	assert_almost_eq(_planner.alpha_for(1), 0.5, 0.001)


func test_a_caption_is_still_there_just_before_one_second() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(0.999)
	assert_eq(_planner.text_for(1), "Ahoy!")
	assert_between(_planner.alpha_for(1), 0.0001, 0.01)


func test_a_caption_is_gone_at_one_second() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(1.0)
	assert_eq(_planner.ship_ids(), [] as Array[int])
	assert_eq(_planner.alpha_for(1), 0.0)


func test_a_new_caption_replaces_the_old_one_and_restarts_its_life() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(0.9)
	_planner.say(1, CaptionPlanner.AYE_AYE)
	assert_eq(_planner.ship_ids(), [1] as Array[int])
	assert_eq(_planner.text_for(1), "Aye aye!")
	assert_eq(_planner.alpha_for(1), 1.0)
	_planner.advance(0.5)
	assert_eq(_planner.text_for(1), "Aye aye!")


func test_two_ships_age_independently() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.advance(0.7)
	_planner.say(2, CaptionPlanner.AYE_AYE)
	_planner.advance(0.3)
	assert_eq(_planner.ship_ids(), [2] as Array[int])
	assert_eq(_planner.alpha_for(2), 1.0)


func test_removing_a_ship_drops_only_its_caption() -> void:
	_planner.say(1, CaptionPlanner.AHOY)
	_planner.say(2, CaptionPlanner.AHOY)
	_planner.remove(1)
	assert_eq(_planner.ship_ids(), [2] as Array[int])


func _cancelled(captain_id: int, ship_id: int, reason: String) -> GameEvent:
	return GameEvent.make(WorkOrders.EVENT_WORK_CANCELLED, 5,
		{"captain_id": captain_id, "ship_id": ship_id, "site_kind": "wreck", "site_id": 1, "reason": reason})


func test_cancelled_work_gets_a_short_line_per_reason() -> void:
	assert_eq(CaptionPlanner.for_work_cancelled(_cancelled(1, 7, "gone"), 1), [7, CaptionPlanner.SITE_GONE])
	assert_eq(CaptionPlanner.for_work_cancelled(_cancelled(1, 7, "no_space"), 1), [7, CaptionPlanner.HOLD_FULL])
	assert_eq(CaptionPlanner.for_work_cancelled(_cancelled(1, 7, "unreachable"), 1), [7, CaptionPlanner.NO_ROUTE])


func test_other_captains_unknown_reasons_and_other_events_say_nothing() -> void:
	assert_eq(CaptionPlanner.for_work_cancelled(_cancelled(2, 7, "gone"), 1), [])
	assert_eq(CaptionPlanner.for_work_cancelled(_cancelled(1, 7, "mystery"), 1), [])
	assert_eq(CaptionPlanner.for_work_cancelled(GameEvent.make("ship_sunk", 5, {"captain_id": 1}), 1), [])
