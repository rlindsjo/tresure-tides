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
