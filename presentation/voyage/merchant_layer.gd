class_name MerchantLayer
extends Node2D
## Merchant ships (neutral grey-brown hull, no flag), their dotted routes, cargo
## crates on deck, paint dots for hits and a wobble while fleeing; and the port
## safety bar by each port the player holds. Reads state only; merchants the
## player cannot see are not drawn.

const HULL_COLOR: Color = Color("8a7560")
const HULL_OUTLINE: Color = Color(0.2, 0.15, 0.1, 0.9)
const SAIL_COLOR: Color = Color("cfc6b4")
const DOT_COLOR: Color = Color(0.9, 0.85, 0.7, 0.7)
const DOT_SPACING_PX: float = 22.0
const HIT_COLOR: Color = Color("d9d9d9")
const BAR_SIZE: Vector2 = Vector2(56.0, 9.0)
const BAR_BACK: Color = Color(0.0, 0.0, 0.0, 0.6)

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
	var seen: Array[Merchant] = visible_merchants()
	for m: Merchant in seen:
		_draw_route(m)
	for m: Merchant in seen:
		_draw_merchant(m)
	for row: Dictionary in port_rows():
		_draw_safety(row["port"], row["safety"])


func _draw_route(m: Merchant) -> void:
	if m.path.is_empty():
		return
	var tile: float = float(ViewConstants.TILE_PX)
	var prev: Vector2 = m.position * tile
	var carry: float = 0.0
	for cell: Vector2i in m.path:
		var next: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * tile
		var seg: Vector2 = next - prev
		var length: float = seg.length()
		if length > 0.001:
			var dir: Vector2 = seg / length
			var d: float = DOT_SPACING_PX - carry
			while d <= length:
				draw_circle(prev + dir * d, 3.0, DOT_COLOR)
				d += DOT_SPACING_PX
			carry = length - (d - DOT_SPACING_PX)
		prev = next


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
	for i: int in m.cargo.size():
		var kind: String = m.cargo[i]
		var tex: Texture2D = art.log_texture() if kind == "wood" else art.crate_texture(kind)
		var spot: Vector2 = at + Vector2(-28.0 + float(i) * 8.0, -26.0)
		draw_texture_rect(tex, Rect2(spot, Vector2(12, 12)), false)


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
