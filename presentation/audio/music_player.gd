class_name MusicPlayer
extends Node
## Plays the tracks of assets/audio/music/ on the Music bus: one track loops,
## several play in order and wrap around. Volume comes from MusicMix. Missing
## files are tolerated silently.

const MUSIC_BUS: String = "Music"
const MUSIC_DIR: String = "res://assets/audio/music/"

var mix := MusicMix.new()
var _player: AudioStreamPlayer
var _tracks: Array[AudioStream] = []
var _current: int = 0


func _ready() -> void:
	AudioHost.ensure_bus(MUSIC_BUS)
	for path: String in AudioFiles.list_sounds(MUSIC_DIR, AudioFiles.MUSIC_EXTENSIONS):
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path) as AudioStream
			if stream != null:
				_tracks.append(stream)
	if _tracks.size() == 1:
		_tracks[0] = AudioFiles.looped(_tracks[0])
	_player = AudioStreamPlayer.new()
	_player.bus = MUSIC_BUS
	_player.volume_db = mix.volume_db()
	add_child(_player)
	_player.finished.connect(_on_finished)
	set_process(not _tracks.is_empty())
	if not _tracks.is_empty():
		_play_current()


## Silences the music at once while `is_muted`.
func set_muted(is_muted: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), is_muted)


## Lowers the music for a moment (victory jingle).
func duck() -> void:
	mix.duck()


func track_count() -> int:
	return _tracks.size()


func _process(delta: float) -> void:
	mix.advance(delta)
	var db: float = mix.volume_db()
	if not is_equal_approx(db, _player.volume_db):
		_player.volume_db = db


func _play_current() -> void:
	_player.stream = _tracks[_current]
	_player.play()


func _on_finished() -> void:
	if _tracks.is_empty():
		return
	_current = MusicPlaylist.next_index(_current, _tracks.size())
	_play_current()
