extends GutTest

func test_music_starts_silent_and_reaches_base_volume_after_fade_in() -> void:
	var mix := MusicMix.new()
	assert_lte(mix.volume_db(), MusicMix.SILENT_DB + 0.01)
	mix.advance(MusicMix.FADE_IN_SECONDS)
	assert_almost_eq(mix.volume_db(), MusicMix.BASE_DB, 0.001)


func test_fade_in_is_halfway_in_gain_at_half_the_time() -> void:
	assert_almost_eq(MusicMix.fade_in_db(1.0), linear_to_db(0.5), 0.001)


func test_fade_in_gets_louder_over_time() -> void:
	assert_gt(MusicMix.fade_in_db(1.5), MusicMix.fade_in_db(0.5))


func test_duck_lowers_music_then_restores_it() -> void:
	var mix := MusicMix.new()
	mix.advance(10.0)
	assert_almost_eq(mix.volume_db(), MusicMix.BASE_DB, 0.001)
	mix.duck()
	mix.advance(MusicMix.DUCK_DOWN_SECONDS + 1.0)
	assert_almost_eq(mix.volume_db(), MusicMix.BASE_DB + MusicMix.DUCK_DB, 0.001)
	mix.advance(MusicMix.DUCK_HOLD_SECONDS + MusicMix.DUCK_UP_SECONDS)
	assert_almost_eq(mix.volume_db(), MusicMix.BASE_DB, 0.001)


func test_duck_ramps_back_up_gradually() -> void:
	var since: float = MusicMix.DUCK_DOWN_SECONDS + MusicMix.DUCK_HOLD_SECONDS \
			+ MusicMix.DUCK_UP_SECONDS / 2.0
	assert_almost_eq(MusicMix.duck_db(since), MusicMix.DUCK_DB / 2.0, 0.001)


func test_no_duck_before_one_is_started() -> void:
	assert_eq(MusicMix.duck_db(-1.0), 0.0)


func test_second_duck_restarts_the_hold() -> void:
	var mix := MusicMix.new()
	mix.advance(10.0)
	mix.duck()
	mix.advance(3.0)
	mix.duck()
	mix.advance(1.0)
	assert_almost_eq(mix.volume_db(), MusicMix.BASE_DB + MusicMix.DUCK_DB, 0.001)


func test_playlist_advances_and_wraps_around() -> void:
	assert_eq(MusicPlaylist.next_index(0, 3), 1)
	assert_eq(MusicPlaylist.next_index(2, 3), 0)
	assert_eq(MusicPlaylist.next_index(0, 1), 0)
	assert_eq(MusicPlaylist.next_index(0, 0), 0)


func after_each() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MusicPlayer.MUSIC_BUS), false)


func test_mp3_is_looped_and_music_extensions_include_mp3() -> void:
	var path: String = MusicPlayer.MUSIC_DIR + "treasure_hunter.mp3"
	if not ResourceLoader.exists(path):
		pending("music track missing")
		return
	var original: AudioStreamMP3 = load(path) as AudioStreamMP3
	var out: AudioStreamMP3 = AudioFiles.looped(original) as AudioStreamMP3
	assert_not_null(out)
	assert_true(out.loop)
	assert_false(original.loop)
	assert_true("mp3" in AudioFiles.MUSIC_EXTENSIONS)


func test_music_folder_is_discovered_and_mute_silences_the_music_bus() -> void:
	assert_false(AudioFiles.list_sounds(MusicPlayer.MUSIC_DIR, AudioFiles.MUSIC_EXTENSIONS).is_empty())
	var host := AudioHost.new(AudioDirector.new())
	add_child_autofree(host)
	assert_gt(host.music.track_count(), 0)
	var bus: int = AudioServer.get_bus_index(MusicPlayer.MUSIC_BUS)
	assert_true(bus >= 0)
	host.director.muted = true
	assert_true(AudioServer.is_bus_mute(bus))
