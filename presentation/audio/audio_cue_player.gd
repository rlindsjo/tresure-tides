class_name AudioCuePlayer
extends RefCounted
## Interface for whatever turns cue names into sound.


func play(_cue: String) -> void:
	push_error("AudioCuePlayer.play is abstract")
