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
