class_name CaptionPlanner
extends RefCounted
## Which short caption each ship is showing and how opaque it is. At most one
## per ship: a new one replaces the old and restarts. Time comes in via advance().

const AHOY: String = "Ahoy!"
const AYE_AYE: String = "Aye aye!"
const SITE_GONE: String = "Someone beat us to it!"
const HOLD_FULL: String = "Hold's full!"
const NO_ROUTE: String = "Can't get there!"
const LIFE_SECONDS: float = 1.0
## Full opacity up to this age, then a linear fade to 0 at LIFE_SECONDS.
const HOLD_SECONDS: float = 0.6


class Caption extends RefCounted:
	var text: String
	var age: float = 0.0

	func _init(new_text: String) -> void:
		text = new_text

	func alpha() -> float:
		return clampf((LIFE_SECONDS - age) / (LIFE_SECONDS - HOLD_SECONDS), 0.0, 1.0)


## The caption for a `work_cancelled` event of `captain_id`'s ship as
## [ship_id, text], or [] for other captains' ships, other events and unknown reasons.
static func for_work_cancelled(event: GameEvent, captain_id: int) -> Array:
	if event.type != WorkOrders.EVENT_WORK_CANCELLED \
			or int(event.data.get("captain_id", -1)) != captain_id:
		return []
	var text: String
	match str(event.data.get("reason", "")):
		WorkOrders.REASON_GONE:
			text = SITE_GONE
		WorkOrders.REASON_NO_SPACE:
			text = HOLD_FULL
		"unreachable":
			text = NO_ROUTE
		_:
			return []
	return [int(event.data["ship_id"]), text]


## ship_id -> Caption
var _captions: Dictionary = {}


func say(ship_id: int, text: String) -> void:
	_captions[ship_id] = Caption.new(text)


func remove(ship_id: int) -> void:
	_captions.erase(ship_id)


func advance(delta: float) -> void:
	for ship_id: int in ship_ids():
		var caption: Caption = _captions[ship_id]
		caption.age += delta
		if caption.age >= LIFE_SECONDS:
			_captions.erase(ship_id)


## Ships with an active caption (a copy, safe to remove while iterating).
func ship_ids() -> Array[int]:
	var out: Array[int] = []
	out.assign(_captions.keys())
	return out


## "" when the ship has no active caption.
func text_for(ship_id: int) -> String:
	var caption: Caption = _captions.get(ship_id)
	return caption.text if caption != null else ""


## 0 when the ship has no active caption.
func alpha_for(ship_id: int) -> float:
	var caption: Caption = _captions.get(ship_id)
	return caption.alpha() if caption != null else 0.0
