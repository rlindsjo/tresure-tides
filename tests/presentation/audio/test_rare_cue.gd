extends GutTest


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_chance_one_always_plays_and_chance_zero_never_does() -> void:
	assert_true(RareCue.new(_rng(1), 1.0, 0.0).should_play(0.0))
	assert_false(RareCue.new(_rng(1), 0.0, 0.0).should_play(0.0))


func test_about_one_in_five_plays_with_a_seeded_rng() -> void:
	var rare := RareCue.new(_rng(42), 0.2, 0.0)
	var hits: int = 0
	for i: int in 2000:
		if rare.should_play(float(i)):
			hits += 1
	assert_between(hits, 300, 500)


func test_a_second_play_within_the_cooldown_is_blocked() -> void:
	var rare := RareCue.new(_rng(1), 1.0, 20.0)
	assert_true(rare.should_play(100.0))
	assert_false(rare.should_play(110.0))
	assert_false(rare.should_play(119.9))


func test_it_plays_again_after_the_cooldown() -> void:
	var rare := RareCue.new(_rng(1), 1.0, 20.0)
	assert_true(rare.should_play(100.0))
	assert_true(rare.should_play(120.0))


func test_a_failed_roll_does_not_start_the_cooldown() -> void:
	var rare := RareCue.new(_rng(1), 0.0, 20.0)
	assert_false(rare.should_play(0.0))
	rare.chance = 1.0
	assert_true(rare.should_play(1.0))
