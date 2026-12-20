class_name AudioDirector
extends RefCounted
## Decides when cues are played: listens to a voyage and forwards cues to its
## player unless muted. Lives for the session; attach it to each new voyage.

var player: AudioCuePlayer
signal mute_changed(is_muted: bool)

var muted: bool = false:
	set(value):
		if value != muted:
			muted = value
			mute_changed.emit(muted)


func _init(new_player: AudioCuePlayer = null) -> void:
	player = new_player if new_player != null else NullAudioPlayer.new()


## Listens to one voyage. The connections end when its nodes are freed.
func attach(runner: VoyageRunner, input: VoyageInput) -> void:
	runner.ticked.connect(_on_ticked.bind(runner))
	runner.selection.picked.connect(_on_ship_picked)
	input.order_given.connect(_on_order_given)


func play(cue: String) -> void:
	if not muted:
		player.play(cue)


func _on_ticked(events: Array[GameEvent], runner: VoyageRunner) -> void:
	for cue: String in AudioCueMap.cues_for(events, runner.voyage.get_state(),
			runner.player_captain_id):
		play(cue)


func _on_ship_picked(_ship_id: int) -> void:
	play(AudioCue.SHIP_SELECT)


func _on_order_given() -> void:
	play(AudioCue.SHIP_ORDER)
