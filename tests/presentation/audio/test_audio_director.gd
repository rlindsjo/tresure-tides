extends GutTest


class RecordingPlayer extends AudioCuePlayer:
	var played: Array[String] = []

	func play(cue: String) -> void:
		played.append(cue)


var _player: RecordingPlayer
var _director: AudioDirector


func before_each() -> void:
	_player = RecordingPlayer.new()
	_director = AudioDirector.new(_player)


func test_a_new_director_is_not_muted() -> void:
	assert_false(_director.muted)


func test_cues_reach_the_player_when_not_muted() -> void:
	_director.play(AudioCue.BANK)
	assert_eq(_player.played, [AudioCue.BANK] as Array[String])


func test_cues_are_dropped_while_muted() -> void:
	_director.muted = true
	_director.play(AudioCue.BANK)
	assert_eq(_player.played, [] as Array[String])


func test_unmuting_plays_later_cues_only() -> void:
	_director.muted = true
	_director.play(AudioCue.BANK)
	_director.muted = false
	_director.play(AudioCue.CLAIM)
	assert_eq(_player.played, [AudioCue.CLAIM] as Array[String])


func test_a_director_without_a_player_uses_the_null_player() -> void:
	assert_true(AudioDirector.new().player is NullAudioPlayer)


func test_the_null_player_accepts_every_cue() -> void:
	var silent := AudioDirector.new(NullAudioPlayer.new())
	for cue: String in AudioCue.ALL:
		silent.play(cue)
	assert_true(silent.player is AudioCuePlayer)


func _result(values: Array[int]) -> VoyageResult:
	var r := VoyageResult.new()
	for i: int in values.size():
		r.rows.append(VoyageResult._make_row(i, values[i], 0, 0))
	r._assign_places()
	return r


func test_a_victory_plays_the_jingle_now_and_schedules_arrr_after_a_delay() -> void:
	var scheduled: Array[Dictionary] = []
	_director.scheduler = func(delay: float, cue: String) -> void:
		scheduled.append({"cue": cue, "delay": delay})
	_director.voyage_ended(_result([10, 5]), 0)
	assert_eq(_player.played, [AudioCue.VICTORY_JINGLE] as Array[String])
	assert_eq(scheduled, [{"cue": AudioCue.ARRR, "delay": 0.5}] as Array[Dictionary])


func test_a_victory_without_a_scheduler_plays_both_cues() -> void:
	_director.voyage_ended(_result([10, 5]), 0)
	assert_eq(_player.played, [AudioCue.VICTORY_JINGLE, AudioCue.ARRR] as Array[String])


func test_a_delayed_cue_is_dropped_if_muted_by_then() -> void:
	var held: Array[String] = []
	_director.scheduler = func(_delay: float, cue: String) -> void: held.append(cue)
	_director.voyage_ended(_result([10, 5]), 0)
	_director.muted = true
	for cue: String in held:
		_director.play(cue)
	assert_eq(_player.played, [AudioCue.VICTORY_JINGLE] as Array[String])


func test_a_loss_or_tie_plays_nothing() -> void:
	_director.voyage_ended(_result([5, 10]), 0)
	_director.voyage_ended(_result([10, 10]), 0)
	assert_eq(_player.played, [] as Array[String])


func test_a_muted_victory_is_silent() -> void:
	_director.muted = true
	_director.voyage_ended(_result([10, 5]), 0)
	assert_eq(_player.played, [] as Array[String])


func test_an_order_sometimes_adds_arrr_and_respects_the_cooldown() -> void:
	var now: Array[float] = [0.0]
	_director.clock = func() -> float: return now[0]
	_director.rare_order = RareCue.new(RandomNumberGenerator.new(), 1.0, 20.0)
	_director._on_order_given()
	now[0] = 5.0
	_director._on_order_given()
	assert_eq(_player.played, [AudioCue.SHIP_ORDER, AudioCue.ARRR, AudioCue.SHIP_ORDER] as Array[String])


func test_an_order_never_adds_arrr_at_chance_zero() -> void:
	_director.rare_order = RareCue.new(RandomNumberGenerator.new(), 0.0, 20.0)
	_director._on_order_given()
	assert_eq(_player.played, [AudioCue.SHIP_ORDER] as Array[String])
