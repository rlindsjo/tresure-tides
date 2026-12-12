extends GutTest
## HarbourAway: what happened while the player was away.

const T0: int = 100000


func _state() -> HarbourState:
	var s: HarbourState = HarbourState.new_game()
	s.last_seen = T0
	return s


func _add(s: HarbourState, id: String, plot: int, level: int, ready_at: int = 0) -> HarbourBuilding:
	var b := HarbourBuilding.new()
	b.id = id
	b.plot = plot
	b.level = level
	b.since = s.last_seen
	if ready_at > 0:
		b.upgrade_to = level + 1
		b.ready_at = ready_at
	s.buildings[id] = b
	return b


func test_nothing_under_a_minute_and_something_at_a_minute() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.SHIPYARD, 1, 0, T0 + 10)
	assert_null(HarbourAway.since(s, T0 + 59))
	var away: HarbourAway = HarbourAway.since(s, T0 + 60)
	assert_eq(away.seconds, 60)
	assert_eq(away.lines(), ["Shipyard is now Lv 1"] as Array[String])


func test_clock_backwards_reports_nothing() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.LUMBER_CAMP, 1, 1)
	assert_null(HarbourAway.since(s, T0 - 5000))


func test_nothing_happened() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.SHIPYARD, 1, 0, T0 + 9000)
	assert_null(HarbourAway.since(s, T0 + 3600))


func test_builds_are_listed_in_completion_order() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.TAVERN, 1, 1, T0 + 50)
	_add(s, BuildingData.SHIPYARD, 2, 0, T0 + 20)
	_add(s, BuildingData.LIGHTHOUSE, 3, 0, T0 + 50)
	var away: HarbourAway = HarbourAway.since(s, T0 + 100)
	assert_eq(away.lines(), ["Shipyard is now Lv 1", "Lighthouse is now Lv 1",
		"Tavern is now Lv 2"] as Array[String])


func test_only_what_was_produced_in_the_window_counts() -> void:
	var s: HarbourState = _state()
	var lumber: HarbourBuilding = _add(s, BuildingData.LUMBER_CAMP, 1, 1)
	lumber.since = T0 - 450  # 3 wood already waiting when the player left
	var fishery: HarbourBuilding = _add(s, BuildingData.FISHERY, 2, 1)
	fishery.stored = 5
	var away: HarbourAway = HarbourAway.since(s, T0 + 360)
	assert_eq([away.wood, away.fish], [2, 2])
	assert_eq(away.lines(), ["+2 wood ready to collect", "+2 fish ready to collect"] as Array[String])


func test_production_stops_at_the_cap() -> void:
	var s: HarbourState = _state()
	var lumber: HarbourBuilding = _add(s, BuildingData.LUMBER_CAMP, 1, 1)
	var cap: int = BuildingData.storage_cap(BuildingData.LUMBER_CAMP, 1)
	lumber.stored = cap - 3
	assert_eq(HarbourAway.since(s, T0 + 1000000).wood, 3)
	lumber.stored = cap
	assert_null(HarbourAway.since(s, T0 + 1000000))


func test_an_upgrade_mid_window_changes_the_rate_from_then_on() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.LUMBER_CAMP, 1, 1, T0 + 300)  # 150 s, then 100 s per wood
	var away: HarbourAway = HarbourAway.since(s, T0 + 600)
	assert_eq(away.wood, 2 + 3)
	assert_eq(away.lines()[0], "Lumber camp is now Lv 2")


func test_a_first_build_produces_only_from_its_completion() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.FISHERY, 1, 0, T0 + 1000)  # 180 s per fish
	assert_eq(HarbourAway.since(s, T0 + 1360).fish, 2)


func test_the_state_is_not_changed() -> void:
	var s: HarbourState = _state()
	_add(s, BuildingData.LUMBER_CAMP, 1, 1, T0 + 300)
	var before: Dictionary = s.to_dict()
	assert_not_null(HarbourAway.since(s, T0 + 600))
	assert_eq(s.to_dict(), before)


func test_merge_adds_a_later_absence() -> void:
	var first := HarbourAway.new()
	first.seconds = 100
	first.wood = 2
	first.builds.append({"name": "Dock", "level": 2})
	var later := HarbourAway.new()
	later.seconds = 70
	later.wood = 1
	later.fish = 4
	later.builds.append({"name": "Dock", "level": 3})
	first.merge(later)
	assert_eq(first.seconds, 170)
	assert_eq(first.lines(), ["Dock is now Lv 2", "Dock is now Lv 3", "+3 wood ready to collect",
		"+4 fish ready to collect"] as Array[String])
