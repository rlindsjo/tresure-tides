class_name VictoryRule
extends RefCounted
## Whether the player counts as the winner of a finished voyage. Pure.


## True when the player is the only captain in first place (a shared first
## place is a tie, not a win).
static func player_won(result: VoyageResult, player_id: int) -> bool:
	var firsts: Array[int] = []
	for row: Dictionary in result.rows:
		if int(row["place"]) == 1:
			firsts.append(int(row["captain_id"]))
	return firsts.size() == 1 and firsts[0] == player_id


## Seconds between the jingle and the voice line.
const ARRR_DELAY: float = 0.5


## What to play when the voyage ends, as {cue, delay} entries (delay in
## seconds); empty unless the player won.
static func victory_plan(result: VoyageResult, player_id: int) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	if player_won(result, player_id):
		plan.append({"cue": AudioCue.VICTORY_JINGLE, "delay": 0.0})
		plan.append({"cue": AudioCue.ARRR, "delay": ARRR_DELAY})
	return plan
