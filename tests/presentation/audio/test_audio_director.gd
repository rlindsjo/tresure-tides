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
