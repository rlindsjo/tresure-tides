class_name MerchantLayer
extends Node2D
## Merchant ships (neutral grey-brown hull, no flag), a compact cargo stack on
## deck with a count badge, paint dots for hits and a wobble while fleeing; and
## the port safety bar by each port the player holds. No route is drawn: where a
## merchant is heading stays a mystery. Reads state only; merchants the player
## cannot see are not drawn.

const HULL_COLOR: Color = Color("8a7560")
const HULL_OUTLINE: Color = Color(0.2, 0.15, 0.1, 0.9)
const SAIL_COLOR: Color = Color("cfc6b4")
const HIT_COLOR: Color = Color("d9d9d9")
const BAR_SIZE: Vector2 = Vector2(56.0, 9.0)
const BAR_BACK: Color = Color(0.0, 0.0, 0.0, 0.6)
const ICON_PX: float = 14.0
const BADGE_FONT_SIZE: int = 16

var runner: VoyageRunner
var art: VoyageArt


func bind(new_runner: VoyageRunner, new_art: VoyageArt) -> void:
	runner = new_runner
	art = new_art
	z_index = ViewConstants.Z_SHIPS - 1


func _process(_delta: float) -> void:
	queue_redraw()


## Merchants the player can see now, in id order.
func visible_merchants() -> Array[Merchant]:
	var state: VoyageState = runner.voyage.get_state()
	var out: Array[Merchant] = []
	for m: Merchant in state.merchants:
		if Visibility.can_see(state, runner.player_captain_id, m.position):
			out.append(m)
	return out


## The player's ports with their safety: dictionaries with "port" and "safety".
func port_rows() -> Array[Dictionary]:
	var state: VoyageState = runner.voyage.get_state()
	var out: Array[Dictionary] = []
	for p: Ports.Port in Ports.of_captain(state, runner.player_captain_id):
		out.append({"port": p, "safety": Ports.safety(state, p.key)})
	return out


func _draw() -> void:
	if runner == null or runner.voyage == null:
		return
	for m: Merchant in visible_merchants():
		_draw_merchant(m)
	for row: Dictionary in port_rows():
		_draw_safety(row["port"], row["safety"])


func _draw_merchant(m: Merchant) -> void:
	var tile: float = float(ViewConstants.TILE_PX)
	var tick_pos: float = float(runner.voyage.get_state().tick) + runner.alpha()
	var at: Vector2 = m.position * tile
	var wobble: float = sin(tick_pos * 0.9) * 0.12 if m.mode == Merchant.Mode.FLEEING else 0.0
	draw_set_transform(at, _heading(m) + wobble, Vector2.ONE)
	var hull := PackedVector2Array([Vector2(34, 0), Vector2(14, 13), Vector2(-26, 13),
			Vector2(-30, 0), Vector2(-26, -13), Vector2(14, -13)])
	draw_colored_polygon(hull, HULL_COLOR)
	draw_polyline(hull + PackedVector2Array([hull[0]]), HULL_OUTLINE, 3.0)
	draw_rect(Rect2(-8, -9, 8, 18), SAIL_COLOR)
	for i: int in m.hits:
		draw_circle(Vector2(18.0 - float(i) * 14.0, 0.0), 5.0, HIT_COLOR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_cargo(m, at)


## Cargo stack on the deck (unrotated) with a count pill just above the hull.
func _draw_cargo(m: Merchant, at: Vector2) -> void:
	var lay: Dictionary = MerchantCargoLayout.layout(m.cargo)
	var icons: Array = lay["icons"]
	if icons.is_empty():
		return
	for i: int in icons.size():
		var kind: String = icons[i]
		var tex: Texture2D = art.log_texture() if kind == "wood" else art.crate_texture(kind)
		var spot: Vector2 = at + Vector2(-ICON_PX * 0.5 - float(icons.size() - 1) * 4.5 + float(i) * 9.0, -ICON_PX * 0.5)
		draw_texture_rect(tex, Rect2(spot, Vector2(ICON_PX, ICON_PX)), false)
	var font: Font = ThemeDB.fallback_font
	var text: String = lay["text"]
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT_SIZE)
	var pill := Rect2(at + Vector2(-size.x * 0.5 - 4.0, -34.0 - size.y), size + Vector2(8.0, 2.0))
	draw_rect(pill, BAR_BACK)
	var base: Vector2 = pill.position + Vector2(4.0, size.y - 3.0)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT_SIZE, 3, Color.BLACK)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT_SIZE, Color.WHITE)


## Heading toward the next waypoint (0 when there is none).
func _heading(m: Merchant) -> float:
	if m.path.is_empty():
		return 0.0
	var target: Vector2 = Vector2(m.path[0]) + Vector2(0.5, 0.5)
	return (target - m.position).angle()


func _draw_safety(port: Ports.Port, safety: int) -> void:
	var tile: float = float(ViewConstants.TILE_PX)
	var top_left: Vector2 = port.centre() * tile + Vector2(-BAR_SIZE.x * 0.5, -tile * 1.1)
	draw_rect(Rect2(top_left - Vector2.ONE * 2.0, BAR_SIZE + Vector2.ONE * 4.0), BAR_BACK)
	draw_rect(Rect2(top_left, Vector2(BAR_SIZE.x * SafetyStyle.fraction(safety), BAR_SIZE.y)),
			SafetyStyle.colour(safety))
	draw_string(ThemeDB.fallback_font, top_left + Vector2(BAR_SIZE.x + 6.0, BAR_SIZE.y + 2.0),
			str(safety), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)
