class_name ToastPlanner
extends RefCounted
## Salvage, dig and rejected-order toasts sit at the ship the event names (the
## wreck may be gone).
## Turns the player's events into floating toasts {text, tile}; tile is a world
## position in tile units. Other captains' events never give a toast.
## item_banked events are summed per banking stop: the sum is shown when the
## stop ends (banking_done) or, if the ship sails off, once nothing more has
## been banked for IDLE_TICKS.

const IDLE_TICKS: int = BankingSystem.ITEM_TICKS * 2
const REJECTED_TEXT: String = "Can't sail there"
const BOUGHT_TEXT: String = "New sloop!"

## Debug builds (the window title says DEBUG): rejection toasts also name the command and
## reason key, an unknown reason never falls back to the sailing text, and each rejection
## is printed with its tick and ids so it can be pasted as feedback.
var debug_text: bool = false

var _bank_gold: int = 0
var _bank_wood: int = 0
var _bank_fish: int = 0
var _bank_last_tick: int = -1


## Toasts for one tick's events, in event order. `state` is the state after the tick.
func plan(state: VoyageState, events: Array[GameEvent], player_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: GameEvent in events:
		if e.type == TimerSystem.EVENT_VOYAGE_ENDED:
			_flush(state, player_id, out)  # a stop cut short by the end still shows
			continue
		if int(e.data.get("captain_id", -1)) != player_id:
			continue
		match e.type:
			BankingSystem.EVENT_ITEM_BANKED:
				_add_banked(e)
			BankingSystem.EVENT_BANKING_DONE:
				_flush(state, player_id, out)
			_:
				var toast: Dictionary = _toast_for(state, e, player_id)
				if not toast.is_empty():
					out.append(toast)
	if _bank_last_tick >= 0 and state.tick - _bank_last_tick > IDLE_TICKS:
		_flush(state, player_id, out)
	return out


func _toast_for(state: VoyageState, e: GameEvent, player_id: int) -> Dictionary:
	match e.type:
		CrateSystem.EVENT_CRATE_COLLECTED:
			var crate: Crate = _crate(state, int(e.data["crate_id"]))
			if crate != null:
				return _toast("+1 %s" % e.data["kind"], _center(crate.tile))
		SalvageSystem.EVENT_WRECK_SALVAGED:
			# At the ship: a wreck emptied this tick is already gone from the state.
			var salvager: Ship = _ship_of(state, e, player_id)
			if salvager != null:
				return _toast("Salvaged: %s" % _salvage_text(e.data), salvager.position)
		SalvageSystem.EVENT_TREASURE_DUG:
			var digger: Ship = _ship_of(state, e, player_id)
			if digger != null:
				return _toast("Treasure! +%d gold" % int(e.data["gold"]), digger.position)
		TreasureReveal.EVENT_TREASURE_REVEALED:
			var found: TreasureSpot = state.get_treasure(int(e.data["spot_id"]))
			if found != null:
				return _toast("Treasure map!", _center(found.tile))
		ClaimSystem.EVENT_ISLAND_CLAIMED:
			return _island_toast(state, int(e.data["island_id"]), "Island claimed!")
		IncomeSystem.EVENT_ISLAND_INCOME:
			return _island_toast(state, int(e.data["island_id"]), "+%d gold" % int(e.data["gold"]))
		CommandSystem.EVENT_ORDER_REJECTED:
			var ship: Ship = _ship_of(state, e, player_id)
			if ship != null:
				var reason: String = String(e.data.get("reason", ""))
				var command: String = String(e.data.get("command", ""))
				if debug_text:
					print("order_rejected tick=%d ship=%s command=%s reason=%s" % [
						state.tick, str(e.data.get("ship_id", -1)), command, reason])
				return _toast(rejected_text(reason, command, debug_text), ship.position)
		ShipPurchase.EVENT_SHIP_BOUGHT:
			var cell: Array = e.data.get("cell", [])
			if cell.size() == 2:
				return _toast(BOUGHT_TEXT, _center(Vector2i(int(cell[0]), int(cell[1]))))
	return {}


## The ship an event is about: its ship_id, else the player's first ship.
func _ship_of(state: VoyageState, e: GameEvent, player_id: int) -> Ship:
	var ship: Ship = state.get_ship(int(e.data.get("ship_id", -1)))
	return ship if ship != null else state.first_ship_of(player_id)


## Readable text for an order_rejected reason. With `debug`, the command and reason key
## are added, and a reason without a text shows only that key.
static func rejected_text(reason: String, command: String = "", debug: bool = false) -> String:
	var key: String = "%s / %s" % [command, reason]
	var text: String = _known_rejected_text(reason)
	if not debug:
		return text if text != "" else REJECTED_TEXT
	return "%s [%s]" % [text, key] if text != "" else "rejected: %s" % key


## "" for a reason without its own text.
static func _known_rejected_text(reason: String) -> String:
	match reason:
		"unreachable":
			return REJECTED_TEXT
		"not_visible":
			return "Target out of sight"
		"no_target":
			return "Target is gone"
		"own_ship":
			return "That's your ship"
		"drenched":
			return "Ship is drenched"
		ShipPurchase.REASON_CLASS_LOCKED:
			return "Ship class locked"
		"not_a_harbour_island":
			return "Not a harbour"
		ShipPurchase.REASON_NOT_ENOUGH_GOLD:
			return "Not enough gold"
		ShipPurchase.REASON_FLEET_FULL:
			return "Fleet is full"
		ShipPurchase.REASON_NOT_AT_HARBOUR:
			return "Go to your harbour first"
		"not_your_ship":
			return "That's not your ship"
	return ""


func _salvage_text(data: Dictionary) -> String:
	var wood: int = 0
	var fish: int = 0
	for item: Variant in data.get("cargo", []):
		if item == "wood":
			wood += 1
		else:
			fish += 1
	return HudFormat.amounts_text(int(data.get("gold", 0)), wood, fish)


func _island_toast(state: VoyageState, island_id: int, text: String) -> Dictionary:
	var island: IslandSite = state.map.get_island(island_id)
	if island == null:
		return {}
	return _toast(text, _center(island.dock))


func _add_banked(e: GameEvent) -> void:
	var amount: int = int(e.data["amount"])
	match String(e.data["item"]):
		"wood":
			_bank_wood += amount
		"fish":
			_bank_fish += amount
		_:
			_bank_gold += amount
	_bank_last_tick = e.tick


func _flush(state: VoyageState, player_id: int, out: Array[Dictionary]) -> void:
	var captain: Captain = state.get_captain(player_id)
	if captain != null and _bank_last_tick >= 0:
		out.append(_toast("Banked %s" % HudFormat.amounts_text(_bank_gold, _bank_wood, _bank_fish),
				_center(captain.home_dock)))
	_bank_gold = 0
	_bank_wood = 0
	_bank_fish = 0
	_bank_last_tick = -1


func _crate(state: VoyageState, crate_id: int) -> Crate:
	for crate: Crate in state.crates:
		if crate.id == crate_id:
			return crate
	return null


static func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


static func _toast(text: String, tile: Vector2) -> Dictionary:
	return {"text": text, "tile": tile}
