extends GutTest


## 20x1 open row, docks at x = 0 and x = 19.
func _balancer() -> LootBalancer:
	var m: SeaMap = SeaMap.create(20, 1)
	var fields: Array[DistanceField] = [DistanceField.from(m, Vector2i(0, 0)), DistanceField.from(m, Vector2i(19, 0))]
	return LootBalancer.new(fields)


func test_means_are_mean_distance_to_nearest_sites_per_dock() -> void:
	var loot: Array[Vector2i] = []
	for x: int in [2, 4, 6, 8, 10, 12, 14]:
		loot.append(Vector2i(x, 0))
	var m: Array[float] = _balancer().means(loot)
	assert_almost_eq(m[0], (2 + 4 + 6 + 8 + 10 + 12) / 6.0, 0.001)
	assert_almost_eq(m[1], (5 + 7 + 9 + 11 + 13 + 15) / 6.0, 0.001)


func test_means_use_all_sites_when_fewer_than_six() -> void:
	var loot: Array[Vector2i] = [Vector2i(3, 0), Vector2i(5, 0)]
	assert_almost_eq(_balancer().means(loot)[0], 4.0, 0.001)


func test_means_agree_with_map_fairness() -> void:
	var map: SeaMap = MapGenerator.generate(3, 4)
	var fields: Array[DistanceField] = []
	for d: Vector2i in map.home_docks:
		fields.append(DistanceField.from(map, d))
	var loot: Array[Vector2i] = MapFairness.loot_sites(map)
	var a: Array[float] = LootBalancer.new(fields).means(loot)
	var b: Array[float] = MapFairness.loot_means(map, loot)
	for i: int in a.size():
		assert_almost_eq(a[i], b[i], 1e-6)


func test_ratio_of_is_largest_over_smallest() -> void:
	assert_almost_eq(LootBalancer.ratio_of([10.0, 12.0, 11.0] as Array[float]), 1.2, 1e-9)
	assert_eq(LootBalancer.ratio_of([] as Array[float]), INF)
	assert_eq(LootBalancer.ratio_of([5.0, INF] as Array[float]), INF)


func test_index_of_extreme_picks_first_on_ties() -> void:
	var m: Array[float] = [3.0, 9.0, 1.0, 9.0, 1.0]
	assert_eq(LootBalancer.index_of_extreme(m, true), 1)
	assert_eq(LootBalancer.index_of_extreme(m, false), 2)


func test_distance_reads_the_docks_field() -> void:
	assert_eq(_balancer().distance(1, Vector2i(15, 0)), 4.0)
	assert_eq(_balancer().dock_count(), 2)
