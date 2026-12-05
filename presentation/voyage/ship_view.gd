class_name ShipView
extends Node2D
## One ship: sprite in the captain's colour, smoothed position and heading
## every frame, and a progress bar while it works. Rivals are drawn only when
## the player can see them (Visibility.can_see); the player's ship always.

const BAR_SIZE: Vector2 = Vector2(48.0, 7.0)
const BAR_OFFSET: Vector2 = Vector2(-24.0, -52.0)
const BAR_BACK: Color = Color(0.0, 0.0, 0.0, 0.6)
const BAR_FILL: Color = Color(0.98, 0.85, 0.25)

var runner: VoyageRunner
var captain_id: int = -1
var _sprite: Sprite2D
var _fraction: float = 0.0


func setup(new_runner: VoyageRunner, art: VoyageArt, new_captain_id: int) -> void:
	runner = new_runner
	captain_id = new_captain_id
	var captain: Captain = runner.voyage.get_state().get_captain(captain_id)
	_sprite = Sprite2D.new()
	_sprite.texture = art.ship_texture(captain.slot if captain != null else 0)
	_sprite.scale = Vector2.ONE * ViewConstants.SHIP_SCALE
	add_child(_sprite)
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Moves and rotates to the smoothed values, and sets visibility.
func refresh() -> void:
	var pos: Vector2 = runner.smoothed_position(captain_id)
	visible = is_shown(pos)
	if not visible:
		return
	position = pos * float(ViewConstants.TILE_PX)
	_sprite.rotation = runner.smoothed_heading(captain_id) + ViewConstants.SHIP_ROTATION_OFFSET
	var fraction: float = progress_fraction()
	if fraction != _fraction:
		_fraction = fraction
		queue_redraw()


## True for the player's own ship, and for rivals the player can see at `pos`.
func is_shown(pos: Vector2) -> bool:
	if captain_id == runner.player_captain_id:
		return true
	return Visibility.can_see(runner.voyage.get_state(), runner.player_captain_id, pos)


## Fraction of the current action done, 0.0 when the ship has no action.
func progress_fraction() -> float:
	var ship: Ship = runner.voyage.get_state().get_ship(captain_id)
	if ship == null:
		return 0.0
	return action_fraction(ship.action_kind, ship.action_progress_ticks)


## Progress of an action of `kind` after `ticks`, in [0, 1]; 0 for no action.
static func action_fraction(kind: int, ticks: int) -> float:
	var total: int = action_total_ticks(kind)
	if total <= 0:
		return 0.0
	return clampf(float(ticks) / float(total), 0.0, 1.0)


static func action_total_ticks(kind: int) -> int:
	match kind:
		Ship.ActionKind.SALVAGE, Ship.ActionKind.DIG:
			return SalvageSystem.WORK_TICKS
		Ship.ActionKind.CLAIM:
			return ClaimSystem.CLAIM_TICKS
		Ship.ActionKind.BANK:
			return BankingSystem.ITEM_TICKS
	return 0


func _draw() -> void:
	if _fraction <= 0.0:
		return
	draw_rect(Rect2(BAR_OFFSET - Vector2.ONE, BAR_SIZE + Vector2(2, 2)), BAR_BACK)
	draw_rect(Rect2(BAR_OFFSET, Vector2(BAR_SIZE.x * _fraction, BAR_SIZE.y)), BAR_FILL)
