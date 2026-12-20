class_name SfxCuePlayer
extends AudioCuePlayer
## Plays cues as sound effects through an AudioHost.

var host: AudioHost


func _init(new_host: AudioHost) -> void:
	host = new_host


func play(cue: String) -> void:
	if is_instance_valid(host):
		host.play_cue(cue)
