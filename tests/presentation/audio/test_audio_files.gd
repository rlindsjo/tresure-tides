extends GutTest

func test_missing_folder_lists_nothing() -> void:
	assert_true(AudioFiles.list_sounds("res://assets/audio/does_not_exist").is_empty())


func test_missing_folder_loads_nothing() -> void:
	assert_true(AudioFiles.load_streams("res://assets/audio/does_not_exist").is_empty())


func test_looped_wav_loops_over_its_whole_16_bit_mono_data() -> void:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	var out: AudioStreamWAV = AudioFiles.looped(wav) as AudioStreamWAV
	assert_eq(out.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(out.loop_end, 4)


func test_host_creates_buses_and_survives_missing_assets() -> void:
	var host := AudioHost.new(AudioDirector.new())
	add_child_autofree(host)
	assert_gte(AudioServer.get_bus_index("SFX"), 0)
	assert_gte(AudioServer.get_bus_index("Ambience"), 0)
	host.play_cue(AudioCue.CANNON)
	pass_test("no crash")


func test_import_and_remap_suffixes_are_stripped() -> void:
	assert_eq(AudioFiles.source_name("x.wav.import"), "x.wav")
	assert_eq(AudioFiles.source_name("x.ogg.remap"), "x.ogg")
	assert_eq(AudioFiles.source_name("x.wav"), "x.wav")


func test_list_sounds_reads_exported_style_names_once() -> void:
	var dir: String = "user://test_audio_files_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	for name: String in ["a.wav.import", "a.wav", "b.ogg.remap", "c.txt", "c.txt.import"]:
		var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
		f.close()
	assert_eq(AudioFiles.list_sounds(dir), [dir + "/a.wav", dir + "/b.ogg"] as Array[String])
	for name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)


func test_muting_the_director_mutes_both_buses_at_once_without_ambience() -> void:
	var director := AudioDirector.new()
	var host := AudioHost.new(director)
	add_child_autofree(host)
	director.muted = true
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")))
	director.muted = false
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
