class_name AudioDirector
extends RefCounted
## Decides when cues are played: listens to a voyage and forwards cues to its
## player unless muted. Lives for the session; attach it to each new voyage.

var player: AudioCuePlayer
signal mute_changed(is_muted: bool)

## Rare voice line on orders; presentation-only randomness, not the sim's.
var rare_order: RareCue = RareCue.new(RandomNumberGenerator.new(), 0.2, 20.0)
## Seconds of real time; replaceable in tests.
var clock: Callable = func() -> float: return Time.get_ticks_msec() / 1000.0

var scheduler: Callable

var muted: bool = false:
	set(value):
		if value != muted:
			muted = value
			mute_changed.emit(muted)


func _init(new_player: AudioCuePlayer = null) -> void:
	rare_order.rng.randomize()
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
	if rare_order.should_play(float(clock.call())):
		play(AudioCue.ARRR)


## Plays the victory jingle, then the voice line after a short delay, if the
## player won; call when the voyage ends. A delayed cue goes through `scheduler`
## (set by the scene: Callable(delay: float, cue: String)); without one it plays
## at once. Mute is checked when the cue actually plays.
func voyage_ended(result: VoyageResult, player_id: int) -> void:
	for step: Dictionary in VictoryRule.victory_plan(result, player_id):
		var delay: float = float(step["delay"])
		if delay > 0.0 and scheduler.is_valid():
			scheduler.call(delay, step["cue"])
		else:
			play(step["cue"])
