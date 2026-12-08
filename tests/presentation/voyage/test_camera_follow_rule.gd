extends GutTest


func test_a_single_ship_recentres_on_order() -> void:
	assert_true(CameraFollowRule.recentre_on_order(1))


func test_a_fleet_does_not_recentre_on_order() -> void:
	assert_false(CameraFollowRule.recentre_on_order(2))
	assert_false(CameraFollowRule.recentre_on_order(5))
