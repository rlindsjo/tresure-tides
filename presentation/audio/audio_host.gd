class_name AudioHost
extends Node
## The node side of the sound: the SFX voice pool, the ambience loops and the
## audio buses. Created once by Main; SfxCuePlayer forwards cues here. Missing
## sound files are tolerated silently.

const SFX_BUS: String = "SFX"
const AMBIENCE_BUS: String = "Ambience"
const POOL_SIZE: int = 12
const AMBIENCE_DIR: String = "res://assets/audio/ambience/"

var director: AudioDirector
var _rng := RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _streams: Dictionary = {}   # cue -> Array[AudioStream], loaded on first use
var _last_variant: Dictionary = {}   # cue -> int
var _waves: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _gull: AudioStreamPlayer
var _creak: AudioStreamPlayer
var _gulls: Array[AudioStream] = []
var _creaks: Array[AudioStream] = []
var _gull_in: float = 0.0
var _creak_in: float = 0.0
var _clock: float = 0.0
var music: MusicPlayer


func _init(new_director: AudioDirector = null) -> void:
	director = new_director
	_rng.randomize()


func _ready() -> void:
	ensure_bus(SFX_BUS)
	ensure_bus(AMBIENCE_BUS)
	for i: int in POOL_SIZE:
		_voices.append(_new_player(SFX_BUS))
	_waves = _loop_player("waves", AmbienceSchedule.WAVES_DB)
	_wind = _loop_player("wind", AmbienceSchedule.wind_db(0.0))
	_gull = _new_player(AMBIENCE_BUS)
	_creak = _new_player(AMBIENCE_BUS)
	_gulls = AudioFiles.load_streams(AMBIENCE_DIR + "gull")
	_creaks = AudioFiles.load_streams(AMBIENCE_DIR + "creak")
	_gull_in = AmbienceSchedule.next_gull_delay(_rng)
	_creak_in = AmbienceSchedule.next_creak_delay(_rng)
	set_process(_has_ambience())
	music = MusicPlayer.new()
	music.name = "Music"
	add_child(music)
	if director != null:
		director.mute_changed.connect(_apply_mute)
		_apply_mute(director.muted)


static func ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func _apply_mute(is_muted: bool) -> void:
	for bus: String in [SFX_BUS, AMBIENCE_BUS]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), is_muted)
	music.set_muted(is_muted)


func _new_player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _loop_player(file_stem: String, volume_db: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _new_player(AMBIENCE_BUS)
	player.volume_db = volume_db
	for ext: String in AudioFiles.EXTENSIONS:
		var path: String = AMBIENCE_DIR + file_stem + "." + ext
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path) as AudioStream
			if stream != null:
				player.stream = AudioFiles.looped(stream)
				player.play()
				break
	return player


func _has_ambience() -> bool:
	return _waves.stream != null or _wind.stream != null \
			or not _gulls.is_empty() or not _creaks.is_empty()


func _process(delta: float) -> void:
	if director != null and director.muted:
		return
	_clock += delta
	if _wind.stream != null:
		_wind.volume_db = AmbienceSchedule.wind_db(_clock)
	_gull_in -= delta
	if _gull_in <= 0.0:
		_gull_in = AmbienceSchedule.next_gull_delay(_rng)
		_one_shot(_gull, _gulls, AmbienceSchedule.gull_pitch(_rng), AmbienceSchedule.GULL_DB)
	_creak_in -= delta
	if _creak_in <= 0.0:
		_creak_in = AmbienceSchedule.next_creak_delay(_rng)
		_one_shot(_creak, _creaks, AmbienceSchedule.creak_pitch(_rng), AmbienceSchedule.CREAK_DB)


func _one_shot(player: AudioStreamPlayer, streams: Array[AudioStream], pitch: float,
		base_db: float) -> void:
	if streams.is_empty():
		return
	player.stream = streams[_rng.randi_range(0, streams.size() - 1)]
	player.pitch_scale = pitch
	player.volume_db = base_db + AmbienceSchedule.random_quieter_db(_rng)
	player.play()


## Plays one variant of `cue` on a free voice, or the oldest one if all are busy.
func play_cue(cue: String) -> void:
	if cue == AudioCue.VICTORY_JINGLE:
		music.duck()
	if _voices.is_empty():
		return
	var streams: Array[AudioStream] = _streams_for(cue)
	var index: int = SfxTable.pick_variant(streams.size(), int(_last_variant.get(cue, -1)), _rng)
	if index < 0:
		return
	_last_variant[cue] = index
	var voice: AudioStreamPlayer = _free_voice()
	voice.stream = streams[index]
	voice.pitch_scale = SfxTable.random_pitch(cue, _rng)
	voice.volume_db = SfxTable.random_volume_db(cue, _rng)
	voice.play()


func _streams_for(cue: String) -> Array[AudioStream]:
	if not _streams.has(cue):
		var all: Array[AudioStream] = []
		for folder: String in SfxTable.folders_for(cue):
			all.append_array(AudioFiles.load_streams(SfxTable.SFX_ROOT + folder))
		_streams[cue] = all
	return _streams[cue]


## An idle voice; if none, the one started longest ago (round robin).
func _free_voice() -> AudioStreamPlayer:
	for voice: AudioStreamPlayer in _voices:
		if not voice.playing:
			return voice
	var oldest: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	return oldest
