extends GutTest
## HarbourSession: the save file behind the harbour screen.

const NOW: int = 10000

var _dir: String = ""


func before_each() -> void:
	_dir = "user://test_session_%d" % Time.get_ticks_usec()


func after_each() -> void:
	var d := DirAccess.open(_dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(_dir)


func test_no_file_gives_a_new_game() -> void:
	var session: HarbourSession = HarbourSession.open(_dir, NOW)
	assert_eq(session.state.to_dict(), HarbourState.new_game().to_dict())


func test_a_saved_change_is_there_after_reopening() -> void:
	var session: HarbourSession = HarbourSession.open(_dir, NOW)
	session.state.gold = 77
	assert_eq(session.save(), "ok")
	assert_eq(HarbourSession.open(_dir, NOW + 1).state.gold, 77)


func test_saving_keeps_the_profile() -> void:
	var save: Dictionary = SaveCodec.new_save(NOW, 1234)
	save["profile"]["voyages_played"] = 5
	assert_eq(SaveStore.new(_dir).save(save), "ok")
	var session: HarbourSession = HarbourSession.open(_dir, NOW + 1)
	session.state.wood = 3
	session.save()
	var stored: SaveResult = SaveStore.new(_dir).load()
	assert_eq(stored.data["profile"], save["profile"])
	assert_eq(stored.data["harbour"]["wood"], 3)


func _write(file_name: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open(_dir.path_join(file_name), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_a_save_from_a_newer_game_is_left_untouched() -> void:
	_write(SaveStore.FILE, "{\"version\": 99}")
	var path: String = _dir.path_join(SaveStore.FILE)
	var before: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var session: HarbourSession = HarbourSession.open(_dir, NOW)
	assert_eq(session.save(), SaveResult.READ_ONLY)
	assert_eq(FileAccess.get_file_as_bytes(path), before)


func test_a_corrupt_save_loads_the_backup_and_keeps_it() -> void:
	var save: Dictionary = SaveCodec.new_save(NOW, 1234)
	save["harbour"]["gold"] = 55
	var good: String = SaveCodec.encode(save)
	_write(SaveStore.FILE, "not a save")
	_write(SaveStore.BAK, good)
	var session: HarbourSession = HarbourSession.open(_dir, NOW + 1)
	assert_eq(session.state.gold, 55)
	assert_eq(session.save(), "ok")
	assert_eq(FileAccess.get_file_as_string(_dir.path_join(SaveStore.BAK)), good)


# --- Voyages -------------------------------------------------------------

## A session with a level 1 tavern and `fish` in stock.
func _tavern_session(fish: int) -> HarbourSession:
	var session: HarbourSession = HarbourSession.open(_dir, NOW)
	var tavern := HarbourBuilding.new()
	tavern.id = BuildingData.TAVERN
	tavern.plot = 1
	tavern.level = 1
	session.state.buildings[tavern.id] = tavern
	session.state.fish = fish
	return session


## A voyage result in which the player banked the given amounts and won (50 % bonus).
func _voyage_result(gold: int, wood: int, fish: int) -> VoyageResult:
	var r := VoyageResult.new()
	r.rows.append(VoyageResult._make_row(1, gold, wood, fish))
	r._assign_places()
	return r


func _stored() -> Dictionary:
	return SaveStore.new(_dir).load().data


func test_plan_feeds_the_crew_and_charges_nothing() -> void:
	var session: HarbourSession = _tavern_session(5)
	var plan: Dictionary = session.plan_voyage(VoyageMode.STANDARD, NOW)
	assert_eq([plan["fed"], plan["fish"], plan["crew_cost"]], [true, 4, 4])
	assert_eq(plan["bonuses"], HarbourEffects.bonuses(session.state, true))
	assert_eq(plan["bonuses"][VoyageBonuses.RELOAD_PERCENT], 90)
	assert_eq(session.state.fish, 5)
	assert_false(FileAccess.file_exists(_dir.path_join(SaveStore.FILE)))


func test_plan_without_enough_fish_is_unfed_and_free() -> void:
	var session: HarbourSession = _tavern_session(3)
	var plan: Dictionary = session.plan_voyage(VoyageMode.STANDARD, NOW)
	assert_eq([plan["fed"], plan["fish"], plan["crew_cost"]], [false, 0, 4])
	assert_eq(plan["bonuses"][VoyageBonuses.RELOAD_PERCENT], 100)
	assert_eq(session.commit_voyage(plan), 1)
	assert_eq(session.state.fish, 3)


func test_plan_completes_due_builds_first() -> void:
	var session: HarbourSession = _tavern_session(5)
	var tavern: HarbourBuilding = session.state.buildings[BuildingData.TAVERN]
	tavern.level = 0
	tavern.upgrade_to = 1
	tavern.ready_at = NOW
	assert_eq(session.plan_voyage(VoyageMode.SPRINT, NOW)["crew_cost"], 2)


func test_commit_pays_the_fish_counts_the_voyage_and_saves() -> void:
	var session: HarbourSession = _tavern_session(9)
	var plan: Dictionary = session.plan_voyage(VoyageMode.LONG_HAUL, NOW)
	assert_eq(session.commit_voyage(plan), 1)
	assert_eq(session.state.fish, 3)
	assert_eq(_stored()["profile"]["voyages_played"], 1)
	assert_eq(_stored()["harbour"]["fish"], 3)
	assert_eq(HarbourSession.open(_dir, NOW).commit_voyage(plan), 2, "serial goes on after reload")


func test_credit_adds_the_players_share_and_saves() -> void:
	var session: HarbourSession = _tavern_session(0)
	var serial: int = session.commit_voyage(session.plan_voyage(VoyageMode.SPRINT, NOW))
	var credit: Dictionary = session.credit_voyage(_voyage_result(10, 4, 6), serial, NOW + 1)
	assert_eq(credit, {"gold": 20, "wood": 4, "fish": 6, "saved": true})
	var again: HarbourSession = HarbourSession.open(_dir, NOW + 2)
	assert_eq([again.state.gold, again.state.wood, again.state.fish], [40, 14, 6])
	assert_eq(again.state.last_credited_serial, serial)


func test_credit_reports_the_clamped_amounts() -> void:
	var session: HarbourSession = _tavern_session(BuildingData.RESOURCE_MAX - 1)
	var credit: Dictionary = session.credit_voyage(_voyage_result(1, 0, 6), 1, NOW)
	assert_eq(credit["fish"], 1)


func test_a_second_credit_of_the_same_serial_gives_nothing() -> void:
	var session: HarbourSession = _tavern_session(0)
	session.credit_voyage(_voyage_result(10, 4, 6), 1, NOW)
	var before: Dictionary = session.state.to_dict()
	assert_eq(session.credit_voyage(_voyage_result(10, 4, 6), 1, NOW), {})
	assert_eq(session.state.to_dict(), before)


func test_credit_says_when_it_could_not_save() -> void:
	_write(SaveStore.FILE, "{\"version\": 99}")
	var session: HarbourSession = HarbourSession.open(_dir, NOW)
	assert_false(session.credit_voyage(_voyage_result(1, 1, 1), 1, NOW)["saved"])
