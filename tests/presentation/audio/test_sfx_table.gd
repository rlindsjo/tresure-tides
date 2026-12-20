extends GutTest

func test_every_cue_maps_to_at_least_one_folder() -> void:
	for cue: String in AudioCue.ALL:
		assert_false(SfxTable.folders_for(cue).is_empty(), cue)


func test_hit_draws_from_splash_and_hit() -> void:
	assert_eq(SfxTable.folders_for(AudioCue.HIT), ["splash", "hit"] as Array[String])


func test_cue_to_folder_table_matches_the_design() -> void:
	assert_eq(SfxTable.folders_for(AudioCue.CANNON), ["cannon"] as Array[String])
	assert_eq(SfxTable.folders_for(AudioCue.MERCHANT_TRADE), ["trade"] as Array[String])
	assert_eq(SfxTable.folders_for(AudioCue.SHIP_SELECT), ["select"] as Array[String])
	assert_eq(SfxTable.folders_for(AudioCue.SHIP_ORDER), ["order"] as Array[String])
	assert_eq(SfxTable.folders_for(AudioCue.LOOT_FISH), ["fish"] as Array[String])
	assert_eq(SfxTable.folders_for(AudioCue.BOTTLE), ["fish"] as Array[String])


func test_unknown_cue_has_no_folders() -> void:
	assert_true(SfxTable.folders_for("nope").is_empty())


func test_pitch_stays_within_range_for_every_cue() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for cue: String in AudioCue.ALL:
		var range: Vector2 = SfxTable.pitch_range(cue)
		for i: int in 100:
			var pitch: float = SfxTable.random_pitch(cue, rng)
			assert_between(pitch, range.x, range.y)


func test_cannon_pitch_range_is_wider_than_select() -> void:
	assert_eq(SfxTable.pitch_range(AudioCue.CANNON), Vector2(0.90, 1.10))
	assert_eq(SfxTable.pitch_range(AudioCue.SHIP_SELECT), Vector2(0.95, 1.05))


func test_volume_jitter_is_within_one_db() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 100:
		assert_between(SfxTable.random_volume_db(AudioCue.BANK, rng),
			SfxTable.volume_db(AudioCue.BANK) - 1.0, SfxTable.volume_db(AudioCue.BANK) + 1.0)


func test_variant_picker_handles_no_variants() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(SfxTable.pick_variant(0, -1, rng), -1)


func test_variant_picker_with_one_variant_returns_it_repeatedly() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(SfxTable.pick_variant(1, 0, rng), 0)


func test_variant_picker_never_repeats_and_uses_all_variants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var last: int = -1
	var seen: Dictionary = {}
	for i: int in 300:
		var pick: int = SfxTable.pick_variant(3, last, rng)
		assert_between(pick, 0, 2)
		assert_ne(pick, last)
		seen[pick] = true
		last = pick
	assert_eq(seen.size(), 3)


func test_arrr_has_a_small_pitch_range() -> void:
	assert_eq(SfxTable.pitch_range(AudioCue.ARRR), Vector2(0.97, 1.03))


func test_victory_jingle_has_no_pitch_jitter_and_uses_the_victory_folder() -> void:
	assert_eq(SfxTable.pitch_range(AudioCue.VICTORY_JINGLE), Vector2(1.0, 1.0))
	assert_eq(SfxTable.folders_for(AudioCue.VICTORY_JINGLE), ["victory"] as Array[String])
