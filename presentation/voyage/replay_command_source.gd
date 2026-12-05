class_name ReplayCommandSource
extends CommandSource
## Plays back the commands of a Replay, in file order within each tick.

var _by_tick: Dictionary = {}


func _init(replay: Replay) -> void:
	for cmd: Command in replay.commands:
		if not _by_tick.has(cmd.tick):
			_by_tick[cmd.tick] = [] as Array[Command]
		var list: Array[Command] = _by_tick[cmd.tick]
		list.append(cmd)


func commands_for_tick(tick: int) -> Array[Command]:
	var list: Array[Command] = []
	if _by_tick.has(tick):
		list.assign(_by_tick[tick])
	return list


func accepts_player_commands() -> bool:
	return false
