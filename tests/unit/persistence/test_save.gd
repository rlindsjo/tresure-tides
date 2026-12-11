extends GutTest
## Save format, migrations and file store (docs/specs/m5.md "Save format and migrations").

const T0: int = 10000
const HOUR: int = 3600

var _dir: String = ""


func before_each() -> void:
	_dir = "user://test_save_%d" % Time.get_ticks_usec()


func after_each() -> void:
	var d := DirAccess.open(_dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(_dir)


## A save with a seeded random harbour: builds, upgrades, collects, cosmetics.
func _busy_save(seed_value: int) -> Dictionary:
	var rng := SeededRandom.new(seed_value)
	var s := HarbourState.new_game()
	s.gold = 2000
	s.wood = 1000
	s.fish = 1000
	s.advance(T0)
	var now: int = T0
	var buildable: Array[String] = [BuildingData.LUMBER_CAMP, BuildingData.FISHERY,
		BuildingData.LIGHTHOUSE, BuildingData.MAP_MAKER, BuildingData.TAVERN,
		BuildingData.SHIPYARD]
	var items: Array = CosmeticData.ITEMS.keys()
	for _i in range(14):
		now += rng.randi_range(0, 3 * HOUR)
		match rng.randi_range(0, 5):
			0, 1:
				var id: String = buildable[rng.randi_range(0, buildable.size() - 1)]
				HarbourRules.build(s, BuildCommand.make(id, rng.randi_range(0, 8), now))
			2:
				var ids: Array = s.buildings.keys()
				ids.sort()
				if not ids.is_empty():
					var pick: String = ids[rng.randi_range(0, ids.size() - 1)]
					HarbourRules.collect(s, CollectCommand.make(pick, now))
			3:
				var item: String = items[rng.randi_range(0, items.size() - 1)]
				CosmeticRules.buy(s, BuyCosmeticCommand.make(item, now))
				CosmeticRules.set_flag(s, SetFlagCommand.make(item, now))
				CosmeticRules.set_sail(s, SetSailCommand.make(item, now))
			4:
				var statue: String = items[rng.randi_range(0, items.size() - 1)]
				CosmeticRules.place_statue(s, PlaceStatueCommand.make(statue, rng.randi_range(7, 8), now))
			_:
				s.advance(now)
	s.advance(now)
	var save := SaveCodec.new_save(T0, rng.randi_range(0, 100000))
	save["profile"]["voyages_played"] = rng.randi_range(0, 50)
	save["harbour"] = s.to_dict()
	assert_not_null(HarbourState.from_dict(save["harbour"]), "generator made a valid harbour")
	return save


func _write(file_name: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open(_dir.path_join(file_name), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _text(d: Dictionary) -> String:
	return JSON.stringify(d)


func test_round_trip_is_byte_identical_and_equal() -> void:
	for seed_value in range(1, 21):
		var save := _busy_save(seed_value)
		var text := SaveCodec.encode(save)
		var r := SaveCodec.decode(text)
		assert_true(r.ok, "seed %d" % seed_value)
		assert_eq(SaveCodec.encode(r.data), text)
		assert_eq(HarbourState.from_dict(r.data["harbour"]).to_dict(), save["harbour"])
		assert_eq(r.data["profile"], save["profile"])


func test_new_save_decodes() -> void:
	var r := SaveCodec.decode(SaveCodec.encode(SaveCodec.new_save(T0, 7)))
	assert_true(r.ok)
	assert_eq(r.data["profile"]["chart_seed"], 7)
	assert_eq(r.data["profile"]["created_at"], T0)


func test_corrupt_text_is_corrupt() -> void:
	assert_eq(SaveCodec.decode("{not json").error, "corrupt")
	assert_eq(SaveCodec.decode("").error, "corrupt")
	assert_eq(SaveCodec.decode("[1,2]").error, "corrupt")


func test_invalid_shapes() -> void:
	var save := SaveCodec.new_save(T0)
	var no_version := save.duplicate(true)
	no_version.erase("version")
	assert_eq(SaveCodec.decode(_text(no_version)).error, "invalid")
	var bad_profile := save.duplicate(true)
	bad_profile["profile"]["chart_counter"] = -1
	assert_eq(SaveCodec.decode(_text(bad_profile)).error, "invalid")
	var extra := save.duplicate(true)
	extra["profile"]["x"] = 1
	assert_eq(SaveCodec.decode(_text(extra)).error, "invalid")
	var bad_harbour := save.duplicate(true)
	bad_harbour["harbour"]["gold"] = -5
	assert_eq(SaveCodec.decode(_text(bad_harbour)).error, "invalid")
	var frac := save.duplicate(true)
	frac["profile"]["voyages_played"] = 1.5
	assert_eq(SaveCodec.decode(_text(frac)).error, "invalid")


func test_newer_version_is_too_new() -> void:
	var save := SaveCodec.new_save(T0)
	save["version"] = SaveCodec.CURRENT_VERSION + 1
	assert_eq(SaveCodec.decode(_text(save)).error, "too_new")


func _rename_step(d: Dictionary) -> Dictionary:
	d["profile"]["voyages_played"] = d["profile"]["played"]
	d["profile"].erase("played")
	return d


func _bump_step(d: Dictionary) -> Dictionary:
	d["profile"]["chart_counter"] += 3
	return d


func _garbage_step(_d: Dictionary) -> Variant:
	return null


## A version 0 fixture: the profile counter is still called "played".
func _v0_fixture(played: int) -> Dictionary:
	var fixture := SaveCodec.new_save(T0)
	fixture["version"] = 0
	fixture["profile"]["played"] = played
	fixture["profile"].erase("voyages_played")
	return fixture


func test_older_fixture_migrates() -> void:
	var r := SaveCodec.decode(_text(_v0_fixture(4)), {0: _rename_step}, 1)
	assert_true(r.ok)
	assert_eq(r.data["version"], 1)
	assert_eq(r.data["profile"]["voyages_played"], 4)
	assert_false(r.data["profile"].has("played"))


func test_two_step_chain_and_missing_step() -> void:
	var text := _text(_v0_fixture(2))
	var r := SaveCodec.decode(text, {0: _rename_step, 1: _bump_step}, 2)
	assert_true(r.ok)
	assert_eq(r.data["version"], 2)
	assert_eq(r.data["profile"]["chart_counter"], 3)
	assert_eq(SaveCodec.decode(text, {0: _rename_step}, 2).error, "invalid")
	assert_eq(SaveCodec.decode(text, {}, 1).error, "invalid")


func test_step_returning_garbage_is_invalid() -> void:
	var text := _text(_v0_fixture(1))
	assert_eq(SaveCodec.decode(text, {0: _garbage_step}, 1).error, "invalid")


func test_store_new_game_when_no_file() -> void:
	var store := SaveStore.new(_dir)
	var r := store.load(T0)
	assert_true(r.ok)
	assert_eq(r.data["profile"]["created_at"], T0)
	assert_false(store.read_only)


func test_store_save_then_load() -> void:
	var store := SaveStore.new(_dir)
	var save := _busy_save(3)
	assert_eq(store.save(save), "ok")
	var r := SaveStore.new(_dir).load()
	assert_true(r.ok)
	assert_eq(SaveCodec.encode(r.data), SaveCodec.encode(save))
	assert_false(FileAccess.file_exists(_dir.path_join(SaveStore.TMP)))


func test_second_save_keeps_backup() -> void:
	var store := SaveStore.new(_dir)
	var a := _busy_save(1)
	store.save(a)
	store.save(_busy_save(2))
	var bak := SaveCodec.decode(FileAccess.get_file_as_string(_dir.path_join(SaveStore.BAK)))
	assert_eq(SaveCodec.encode(bak.data), SaveCodec.encode(a))


func test_corrupt_file_falls_back_to_backup_and_is_kept() -> void:
	var store := SaveStore.new(_dir)
	var a := _busy_save(1)
	store.save(a)
	store.save(_busy_save(2))
	var f := FileAccess.open(_dir.path_join(SaveStore.FILE), FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var r := SaveStore.new(_dir).load()
	assert_true(r.ok)
	assert_eq(SaveCodec.encode(r.data), SaveCodec.encode(a))
	assert_eq(FileAccess.get_file_as_string(_dir.path_join(SaveStore.CORRUPT_COPY)), "{broken")
	assert_true(FileAccess.file_exists(_dir.path_join(SaveStore.FILE)))


func test_corrupt_without_backup_gives_new_game_with_error() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open(_dir.path_join(SaveStore.FILE), FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	var store := SaveStore.new(_dir)
	var r := store.load(T0)
	assert_false(r.ok)
	assert_eq(r.error, "corrupt")
	assert_eq(r.data["profile"]["created_at"], T0)
	assert_eq(store.save(r.data), "ok")


func test_too_new_file_is_read_only_and_never_overwritten() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var newer := SaveCodec.new_save(T0)
	newer["version"] = SaveCodec.CURRENT_VERSION + 1
	var text := _text(newer)
	var f := FileAccess.open(_dir.path_join(SaveStore.FILE), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	var store := SaveStore.new(_dir)
	var r := store.load()
	assert_eq(r.error, "too_new")
	assert_true(r.read_only)
	assert_eq(store.save(r.data), "read_only")
	assert_eq(FileAccess.get_file_as_string(_dir.path_join(SaveStore.FILE)), text)


func test_round_trip_generator_reaches_varied_harbours() -> void:
	var varied: int = 0
	for seed_value in range(1, 21):
		var h: Dictionary = _busy_save(seed_value)["harbour"]
		if h["owned_cosmetics"].size() > 2 and h["buildings"].size() > 1:
			varied += 1
	assert_gt(varied, 0)


func test_bad_main_never_replaces_a_good_backup() -> void:
	var a := _busy_save(1)
	var store := SaveStore.new(_dir)
	store.save(a)
	store.save(_busy_save(2))
	_write(SaveStore.FILE, "{broken")
	assert_eq(SaveCodec.encode(SaveStore.new(_dir).load().data), SaveCodec.encode(a))
	# A save that crashed before its rename leaves no main file: the backup still stands.
	DirAccess.open(_dir).remove(SaveStore.FILE)
	assert_eq(SaveCodec.encode(SaveStore.new(_dir).load().data), SaveCodec.encode(a))
	# A normal save after a bad main works and keeps the corrupt text.
	_write(SaveStore.FILE, "{broken")
	var s3 := SaveStore.new(_dir)
	s3.load()
	var c := _busy_save(4)
	assert_eq(s3.save(c), "ok")
	assert_eq(SaveCodec.encode(SaveStore.new(_dir).load().data), SaveCodec.encode(c))
	assert_true(FileAccess.file_exists(_dir.path_join(SaveStore.CORRUPT_COPY)))
	assert_eq(SaveCodec.encode(SaveCodec.decode(
		FileAccess.get_file_as_string(_dir.path_join(SaveStore.BAK))).data), SaveCodec.encode(a))


func test_too_new_backup_is_read_only() -> void:
	var newer := SaveCodec.new_save(T0)
	newer["version"] = SaveCodec.CURRENT_VERSION + 1
	_write(SaveStore.BAK, _text(newer))
	var store := SaveStore.new(_dir)
	var r := store.load()
	assert_eq(r.error, "too_new")
	assert_true(r.read_only)
	assert_eq(store.save(r.data), "read_only")


func test_fresh_store_refuses_to_overwrite_newer_file() -> void:
	var newer := SaveCodec.new_save(T0)
	newer["version"] = SaveCodec.CURRENT_VERSION + 1
	_write(SaveStore.FILE, _text(newer))
	var store := SaveStore.new(_dir)
	assert_eq(store.save(SaveCodec.new_save(T0)), "read_only")
	assert_eq(FileAccess.get_file_as_string(_dir.path_join(SaveStore.FILE)), _text(newer))


func test_both_files_corrupt_keeps_both_texts() -> void:
	_write(SaveStore.FILE, "main-bad")
	_write(SaveStore.BAK, "bak-bad")
	var r := SaveStore.new(_dir).load(T0)
	assert_false(r.ok)
	assert_eq(r.error, "corrupt")
	var kept: Array[String] = [
		FileAccess.get_file_as_string(_dir.path_join("save.corrupt.json")),
		FileAccess.get_file_as_string(_dir.path_join("save.corrupt.1.json"))]
	kept.sort()
	assert_eq(kept, ["bak-bad", "main-bad"])


func test_complete_tmp_is_used_when_main_is_missing() -> void:
	var a := _busy_save(5)
	_write(SaveStore.TMP, SaveCodec.encode(a))
	_write(SaveStore.BAK, SaveCodec.encode(_busy_save(6)))
	var r := SaveStore.new(_dir).load()
	assert_eq(SaveCodec.encode(r.data), SaveCodec.encode(a))


func test_huge_chart_seed_is_masked_and_valid() -> void:
	var save := SaveCodec.new_save(T0, 0x7FFFFFFFFFFFFFFF)
	assert_true(SaveCodec.decode(SaveCodec.encode(save)).ok)


func test_migration_step_that_is_not_callable_is_invalid() -> void:
	assert_eq(SaveCodec.decode(_text(_v0_fixture(1)), {0: 5}, 1).error, "invalid")


func test_save_refuses_an_invalid_save() -> void:
	var store := SaveStore.new(_dir)
	var bad := SaveCodec.new_save(T0)
	bad["harbour"]["gold"] = -1
	assert_eq(store.save(bad), "invalid")
	assert_false(FileAccess.file_exists(_dir.path_join(SaveStore.FILE)))
