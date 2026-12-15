extends GutTest
## AmbienceMotion: pure, deterministic, capped, wrapped.

const WORLD: Vector2 = Vector2(2000, 1500)


func test_hash01_is_stable_and_in_range() -> void:
	for i in 50:
		var v: float = AmbienceMotion.hash01(i, 7, 3)
		assert_eq(v, AmbienceMotion.hash01(i, 7, 3))
		assert_true(v >= 0.0 and v < 1.0)


func test_hash01_differs_by_input() -> void:
	assert_ne(AmbienceMotion.hash01(1, 2, 3), AmbienceMotion.hash01(2, 1, 3))


func test_cloud_center_is_deterministic() -> void:
	assert_eq(AmbienceMotion.cloud_center(2, 12.5, WORLD, 9), AmbienceMotion.cloud_center(2, 12.5, WORLD, 9))


func test_cloud_drifts_slowly_over_time() -> void:
	var a: Vector2 = AmbienceMotion.cloud_center(0, 0.0, WORLD, 5)
	var b: Vector2 = AmbienceMotion.cloud_center(0, 1.0, WORLD, 5)
	assert_ne(a, b)
	assert_lt(a.distance_to(b), 40.0)


func test_cloud_stays_inside_wrapped_area() -> void:
	for step in 200:
		var c: Vector2 = AmbienceMotion.cloud_center(1, float(step) * 97.0, WORLD, 4)
		assert_true(c.x >= -300.0 and c.x < WORLD.x + 300.0)
		assert_true(c.y >= -300.0 and c.y < WORLD.y + 300.0)


func test_gull_stays_within_orbit_of_anchor() -> void:
	var anchor := Vector2(500, 500)
	for step in 100:
		var p: Vector2 = AmbienceMotion.gull_position(anchor, 3, float(step) * 0.7, 1)
		assert_lte(p.distance_to(anchor), AmbienceMotion.GULL_RADIUS_MAX + 0.01)


func test_gull_flap_in_range() -> void:
	for step in 50:
		assert_lte(absf(AmbienceMotion.gull_flap(2, float(step) * 0.31, 8)), 1.0)


func test_shimmer_alpha_in_unit_range_and_pulses() -> void:
	var lo: float = 1.0
	var hi: float = 0.0
	for step in 100:
		var a: float = AmbienceMotion.shimmer_alpha(4, float(step) * 0.1, 2)
		assert_true(a >= 0.0 and a <= 1.0)
		lo = minf(lo, a)
		hi = maxf(hi, a)
	assert_eq(lo, 0.0)
	assert_gt(hi, 0.9)


func test_pick_points_is_capped_and_deterministic() -> void:
	var loop := PackedVector2Array()
	for i in 500:
		loop.append(Vector2(i, i * 2))
	var loops: Array[PackedVector2Array] = [loop]
	var a: PackedVector2Array = AmbienceMotion.pick_points(loops, 40, 3)
	assert_eq(a.size(), 40)
	assert_eq(a, AmbienceMotion.pick_points(loops, 40, 3))
	for p: Vector2 in a:
		assert_true(loop.has(p))


func test_time_from_tick_counts_twenty_ticks_per_second() -> void:
	assert_eq(AmbienceMotion.time_from_tick(0), 0.0)
	assert_eq(AmbienceMotion.time_from_tick(40), 2.0)
	assert_almost_eq(AmbienceMotion.time_from_tick(10, 0.5), 0.525, 0.000001)


func test_time_from_tick_clamps_alpha() -> void:
	assert_eq(AmbienceMotion.time_from_tick(20, -1.0), AmbienceMotion.time_from_tick(20))
	assert_eq(AmbienceMotion.time_from_tick(20, 9.0), AmbienceMotion.time_from_tick(21))


func test_sparkle_alpha_is_deterministic_in_range_and_twinkles() -> void:
	var lo: float = 1.0
	var hi: float = 0.0
	for tick in 400:
		var t: float = AmbienceMotion.time_from_tick(tick)
		var a: float = AmbienceMotion.sparkle_alpha(3, t, 14)
		assert_eq(a, AmbienceMotion.sparkle_alpha(3, t, 14))
		lo = minf(lo, a)
		hi = maxf(hi, a)
	assert_eq(lo, 0.0)
	assert_between(hi, 0.9, 1.0)


func test_foam_alpha_stays_in_range() -> void:
	for tick in 300:
		for band in 2:
			for group in 3:
				var a: float = AmbienceMotion.foam_alpha(band, group, AmbienceMotion.time_from_tick(tick))
				assert_between(a, 0.0, AmbienceMotion.FOAM_MAX_ALPHA)


func test_foam_bands_crossfade() -> void:
	var out_t: float = PI * 0.5 / 0.9
	var in_t: float = PI * 1.5 / 0.9
	assert_gt(AmbienceMotion.foam_alpha(1, 0, out_t), AmbienceMotion.foam_alpha(1, 0, in_t))
	assert_lt(AmbienceMotion.foam_alpha(0, 0, out_t), AmbienceMotion.foam_alpha(0, 0, in_t))


func test_pick_points_handles_empty_and_small_input() -> void:
	var none: Array[PackedVector2Array] = []
	assert_eq(AmbienceMotion.pick_points(none, 10, 1).size(), 0)
	var small: Array[PackedVector2Array] = [PackedVector2Array([Vector2.ZERO, Vector2.ONE])]
	assert_eq(AmbienceMotion.pick_points(small, 10, 1).size(), 2)
	assert_eq(AmbienceMotion.pick_points(small, 0, 1).size(), 0)
