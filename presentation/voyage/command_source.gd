class_name CommandSource
extends RefCounted
## Supplies commands to a VoyageRunner (a replay, an AI, a network peer).
## Base class: supplies nothing and lets the player play.


## Commands that must be submitted before the given tick runs.
func commands_for_tick(_tick: int) -> Array[Command]:
	return []


## False for sources that script the whole voyage (replays).
func accepts_player_commands() -> bool:
	return true
