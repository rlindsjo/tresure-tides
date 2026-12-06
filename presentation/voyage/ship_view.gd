class_name ShipView
extends Node2D
## One ship: sprite in the captain's colour, smoothed position and heading
## every frame, and a progress bar while it works. Rivals are drawn only when
## the player can see them (Visibility.can_see); the player's ship always.

## Seconds for the drawn heading to cover about 63% of a turn.
const HEADING_TIME_CONSTANT: float = 0.15
const BAR_SIZE: Vector2 = Vector2(48.0, 7.0)
const BAR_OFFSET: Vector2 = Vector2(-24.0, -52.0)
const RING_RADIUS: float = 40.0
const RING_OUTLINE: Color = Color(1.0, 1.0, 1.0, 0.9)
const BAR_BACK: Color = Color(0.0, 0.0, 0.0, 0.6)
const BAR_FILL: Color = Color(0.98, 0.85, 0.25)

var runner: VoyageRunner
var ship_id: int = -1
var captain_id: int = -1
var _sprite: Sprite2D
var _fraction: float = 0.0
## Heading actually drawn: eased toward the sim heading, which jumps by 45
## degrees where the grid path turns.
var _shown_heading: float = 0.0
var _snap_heading: bool = true


func setup(new_runner: VoyageRunner, art: VoyageArt, new_ship_id: int) -> void:
	runner = new_runner
	ship_id = new_ship_id
	var own: Ship = runner.voyage.get_state().get_ship(ship_id)
	captain_id = own.captain_id if own != null else -1
	var captain: Captain = runner.voyage.get_state().get_captain(captain_id)
	runner.selection.changed.connect(queue_redraw)
	_sprite = Sprite2D.new()
	_sprite.texture = art.ship_texture(captain.slot if captain != null else 0)
	_sprite.scale = Vector2.ONE * ViewConstants.SHIP_SCALE
	add_child(_sprite)
	var boat: BoatView = BoatView.new()
	boat.setup(runner, ship_id)
	add_child(boat)
	var crew: CrewView = CrewView.new()
	crew.setup(runner, ship_id)
	add_child(crew)
	refresh()


func _process(delta: float) -> void:
	refresh(delta)


## Moves and rotates to the smoothed values, and sets visibility.
func refresh(delta: float = 0.0) -> void:
	var pos: Vector2 = runner.smoothed_position(ship_id)
	visible = is_shown(pos)
	if not visible:
		_snap_heading = true  # appears pointing the right way, not turning in
		return
	position = pos * float(ViewConstants.TILE_PX)
	var target: float = runner.smoothed_heading(ship_id)
	_shown_heading = target if _snap_heading \
			else ease_heading(_shown_heading, target, delta)
	_snap_heading = false
	_sprite.rotation = _shown_heading + ViewConstants.SHIP_ROTATION_OFFSET
	var fraction: float = progress_fraction()
	if fraction != _fraction:
		_fraction = fraction
		queue_redraw()


## The rotation of the sprite right now.
func sprite_rotation() -> float:
	return _sprite.rotation


## Exponential approach of `current` to `target` (radians, shortest way round).
static func ease_heading(current: float, target: float, delta: float,
		time_constant: float = HEADING_TIME_CONSTANT) -> float:
	var weight: float = 1.0 - exp(-maxf(delta, 0.0) / time_constant)
	return lerp_angle(current, target, weight)


## True for the player's own ship, and for rivals the player can see at `pos`.
func is_shown(pos: Vector2) -> bool:
	if captain_id == runner.player_captain_id:
		return true
	return Visibility.can_see(runner.voyage.get_state(), runner.player_captain_id, pos)


## Fraction of the current action done, 0.0 when the ship has no action.
func progress_fraction() -> float:
	var ship: Ship = runner.voyage.get_state().get_ship(ship_id)
	if ship == null:
		return 0.0
	return action_fraction(ship.action_kind, ship.action_progress_ticks)


## Progress of an action of `kind` after `ticks`, in [0, 1]; 0 for no action.
static func action_fraction(kind: int, ticks: int) -> float:
	var total: int = action_total_ticks(kind)
	if total <= 0:
		return 0.0
	return clampf(float(ticks) / float(total), 0.0, 1.0)


## The bank bar restarts for every cargo item (ITEM_TICKS each): accepted.
static func action_total_ticks(kind: int) -> int:
	match kind:
		Ship.ActionKind.SALVAGE, Ship.ActionKind.DIG:
			return SalvageSystem.WORK_TICKS
		Ship.ActionKind.CLAIM:
			return ClaimSystem.CLAIM_TICKS
		Ship.ActionKind.BANK:
			return BankingSystem.ITEM_TICKS
	return 0


## True while this is the player's selected ship.
func is_selected() -> bool:
	return ship_id == runner.selection.selected_id


func _draw() -> void:
	if is_selected():
		var captain: Captain = runner.voyage.get_state().get_captain(captain_id)
		var color: Color = ViewConstants.slot_color(captain.slot if captain != null else 0)
		draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 48, RING_OUTLINE, 9.0, true)
		draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 48, color, 5.0, true)
	if _fraction <= 0.0:
		return
	draw_rect(Rect2(BAR_OFFSET - Vector2.ONE, BAR_SIZE + Vector2(2, 2)), BAR_BACK)
	draw_rect(Rect2(BAR_OFFSET, Vector2(BAR_SIZE.x * _fraction, BAR_SIZE.y)), BAR_FILL)
