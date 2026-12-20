class_name AudioCueMap
extends RefCounted
## Which cues the player hears for one tick's sim events. Pure: reads only.


## Cue names for `events`, each at most once, in AudioCue.ALL order. Only events
## that concern captain `player_id` give a cue.
static func cues_for(events: Array[GameEvent], state: VoyageState,
		player_id: int) -> Array[String]:
	var found: Dictionary = {}
	for event: GameEvent in events:
		var cue: String = _cue_of(event, state, player_id)
		if cue != "":
			found[cue] = true
	var out: Array[String] = []
	for cue: String in AudioCue.ALL:
		if found.has(cue):
			out.append(cue)
	return out


## The cue for one event, or "" if it has none or does not concern the player.
static func _cue_of(event: GameEvent, state: VoyageState, player_id: int) -> String:
	var data: Dictionary = event.data
	var own: bool = int(data.get("captain_id", -1)) == player_id
	var shot_by_player: bool = int(data.get("shooter_captain_id", -1)) == player_id
	match event.type:
		CannonSystem.EVENT_SHOT_FIRED:
			# captain_id is the shooter; the victim is only known through the target.
			return AudioCue.CANNON if own or _targets_player(data, state, player_id) else ""
		CannonSystem.EVENT_SHIP_HIT:
			# captain_id is the victim.
			return AudioCue.HIT if own or shot_by_player else ""
		PaintRules.EVENT_SHIP_DRENCHED:
			return AudioCue.DRENCH if own or shot_by_player else ""
		MerchantSystem.EVENT_MERCHANT_HIT:
			# captain_id is the raider.
			return AudioCue.HIT if own else ""
		MerchantSystem.EVENT_MERCHANT_DRENCHED:
			return AudioCue.DRENCH if own else ""
		MerchantSystem.EVENT_MERCHANT_TRADED:
			# captain_id is the port owner; a payout of 0 is no payment.
			return AudioCue.MERCHANT_TRADE if own and int(data.get("payout", 0)) > 0 else ""
		BankingSystem.EVENT_ITEM_BANKED:
			return AudioCue.BANK if own else ""
		ClaimSystem.EVENT_ISLAND_CLAIMED:
			return AudioCue.CLAIM if own else ""
		CrateSystem.EVENT_CRATE_COLLECTED, DroppedCrateSystem.EVENT_CRATE_GRABBED:
			if not own:
				return ""
			return AudioCue.LOOT_FISH if data.get("kind", "") == "fish" else AudioCue.LOOT_TREASURE
		SalvageSystem.EVENT_WRECK_SALVAGED, SalvageSystem.EVENT_TREASURE_DUG:
			return AudioCue.LOOT_TREASURE if own else ""
		BottleSystem.EVENT_BOTTLE_COLLECTED:
			return AudioCue.BOTTLE if own else ""
	return ""


static func _targets_player(data: Dictionary, state: VoyageState, player_id: int) -> bool:
	if data.get("target_kind", "") != TargetCommand.KIND_SHIP:
		return false
	var target: Ship = state.get_ship(int(data.get("target_id", -1)))
	return target != null and target.captain_id == player_id
