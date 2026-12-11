extends GutTest
## HarbourEffects: bonuses per building level, feeding (docs/specs/m5.md
## "Effects on a voyage").



## A new game with `id` set to `level` (0 removes it; the dock stays unless named).
func _harbour(levels: Dictionary = {}) -> HarbourState:
	var s := HarbourState.new_game()
	var plot: int = 1
	for id: String in levels:
		var level: int = levels[id]
		if level == 0:
			s.buildings.erase(id)
			continue
		var b: HarbourBuilding = s.buildings.get(id, null)
		if b == null:
			b = HarbourBuilding.new()
			b.id = id
			b.plot = plot
			plot += 1
			s.buildings[id] = b
		b.level = level
	return s


func test_new_game_gives_default_bonuses() -> void:
	var b: Dictionary = HarbourEffects.bonuses(HarbourState.new_game(), true)
	assert_eq(b, VoyageBonuses.defaults())
	assert_true(VoyageBonuses.is_valid(b))
	assert_true(VoyageBonuses.is_default(b))


func test_lighthouse_vision_bonus_at_every_level() -> void:
	for level: int in [0, 1, 2]:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.LIGHTHOUSE: level}), true)
		assert_eq(b[VoyageBonuses.VISION_BONUS], level, "lighthouse %d" % level)


func test_dock_trade_fee_and_clean_ticks_at_every_level() -> void:
	var expected: Dictionary = {1: [100, 60], 2: [125, 40], 3: [150, 20]}
	for level: int in expected:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.DOCK: level}), true)
		assert_eq([b[VoyageBonuses.TRADE_FEE_PERCENT], b[VoyageBonuses.CLEAN_TICKS]], expected[level], "dock %d" % level)


func test_missing_dock_behaves_like_level_one() -> void:
	var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.DOCK: 0}), true)
	assert_eq([b[VoyageBonuses.TRADE_FEE_PERCENT], b[VoyageBonuses.CLEAN_TICKS]], [100, 60])


func test_shipyard_unlocks_brigantine_at_two_and_galleon_at_three() -> void:
	var expected: Dictionary = {0: ["sloop"], 1: ["sloop"], 2: ["sloop", "brigantine"],
		3: ["sloop", "brigantine", "galleon"]}
	for level: int in expected:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.SHIPYARD: level}), true)
		assert_eq(b[VoyageBonuses.BUYABLE_CLASSES], expected[level], "shipyard %d" % level)


func test_map_maker_gives_a_start_map_piece_only_at_level_two() -> void:
	var expected: Dictionary = {0: 0, 1: 0, 2: 1}
	for level: int in expected:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.MAP_MAKER: level}), true)
		assert_eq(b[VoyageBonuses.START_MAP_PIECES], expected[level], "map maker %d" % level)


func test_fed_tavern_perks_at_every_level() -> void:
	var expected: Dictionary = {0: [100, 100, 100], 1: [90, 85, 85], 2: [80, 70, 70],
		3: [70, 55, 55]}
	for level: int in expected:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.TAVERN: level}), true)
		assert_eq([b[VoyageBonuses.RELOAD_PERCENT], b[VoyageBonuses.SALVAGE_PERCENT], b[VoyageBonuses.CLAIM_PERCENT]],
			expected[level], "tavern %d" % level)


func test_unfed_crew_keeps_tavern_keys_at_100() -> void:
	for level: int in [0, 1, 2, 3]:
		var b: Dictionary = HarbourEffects.bonuses(_harbour({BuildingData.TAVERN: level}), false)
		assert_eq([b[VoyageBonuses.RELOAD_PERCENT], b[VoyageBonuses.SALVAGE_PERCENT], b[VoyageBonuses.CLAIM_PERCENT]],
			[100, 100, 100], "tavern %d" % level)


func test_unfed_crew_keeps_the_other_buildings_bonuses() -> void:
	var s: HarbourState = _harbour({BuildingData.DOCK: 3, BuildingData.LIGHTHOUSE: 2,
		BuildingData.TAVERN: 3})
	var b: Dictionary = HarbourEffects.bonuses(s, false)
	assert_eq([b[VoyageBonuses.VISION_BONUS], b[VoyageBonuses.TRADE_FEE_PERCENT], b[VoyageBonuses.RELOAD_PERCENT]], [2, 150, 100])


func test_a_building_under_construction_counts_at_its_current_level() -> void:
	var s: HarbourState = _harbour({BuildingData.LIGHTHOUSE: 1})
	s.buildings[BuildingData.LIGHTHOUSE].upgrade_to = 2
	s.buildings[BuildingData.LIGHTHOUSE].ready_at = 999
	assert_eq(HarbourEffects.bonuses(s, true)[VoyageBonuses.VISION_BONUS], 1)


func test_fully_upgraded_harbour_gives_valid_bonuses() -> void:
	var levels: Dictionary = {}
	for id: String in BuildingData.IDS:
		levels[id] = BuildingData.max_level(id)
	var b: Dictionary = HarbourEffects.bonuses(_harbour(levels), true)
	assert_eq(VoyageBonuses.error(b), "")
	assert_eq(b, {VoyageBonuses.VISION_BONUS: 2, VoyageBonuses.TRADE_FEE_PERCENT: 150, VoyageBonuses.CLEAN_TICKS: 20,
		VoyageBonuses.BUYABLE_CLASSES: ["sloop", "brigantine", "galleon"], VoyageBonuses.START_MAP_PIECES: 1,
		VoyageBonuses.RELOAD_PERCENT: 70, VoyageBonuses.SALVAGE_PERCENT: 55, VoyageBonuses.CLAIM_PERCENT: 55})


func test_feed_cost_per_mode() -> void:
	assert_eq(HarbourEffects.feed_cost(VoyageMode.SPRINT), 2)
	assert_eq(HarbourEffects.feed_cost(VoyageMode.STANDARD), 4)
	assert_eq(HarbourEffects.feed_cost(VoyageMode.LONG_HAUL), 6)
	assert_eq(HarbourEffects.feed_cost(-1), 0, "unknown mode")


func test_crew_costs_nothing_without_a_tavern() -> void:
	var none: HarbourState = HarbourState.new_game()
	assert_eq(HarbourEffects.crew_cost(none, VoyageMode.LONG_HAUL), 0)
	assert_true(HarbourEffects.can_feed(none, VoyageMode.LONG_HAUL))
	var tavern: HarbourState = _harbour({BuildingData.TAVERN: 1})
	assert_eq(HarbourEffects.crew_cost(tavern, VoyageMode.LONG_HAUL), 6)


func test_can_feed_needs_the_fish() -> void:
	var s: HarbourState = _harbour({BuildingData.TAVERN: 2})
	s.fish = 3
	assert_true(HarbourEffects.can_feed(s, VoyageMode.SPRINT))
	assert_false(HarbourEffects.can_feed(s, VoyageMode.STANDARD))
	s.fish = 4
	assert_true(HarbourEffects.can_feed(s, VoyageMode.STANDARD))
