class_name EventLayer
extends Node2D
## Minimal drawing of the M4 additions, read from state and events only: the fog
## bank disc, tailwind streaks, the serpent, bottles, the leader glint, and a
## 3 s banner when an event starts. Drawn above the ships, below the fog layer.

const FOG_COLOR: Color = Color(0.9, 0.93, 0.95, 0.5)
const STREAK_COLOR: Color = Color(1, 1, 1, 0.45)
const GLINT_COLOR: Color = Color(1.0, 0.85, 0.3, 0.8)
const SERPENT_COLOR: Color = Color(0.2, 0.6, 0.3)
const PUFF_SECONDS: float = 0.8

var runner: VoyageRunner
var banner: Label
var _banner_left: float = 0.0
## [{pos: Vector2 (tiles), left: float}]
var _puffs: Array[Dictionary] = []


func bind(new_runner: VoyageRunner) -> void:
	runner = new_runner
	z_index = ViewConstants.Z_SHIPS + 2
	var canvas := CanvasLayer.new()
	canvas.layer = 8
	add_child(canvas)
	banner = Label.new()
	banner.visible = false
	banner.add_theme_font_size_override("font_size", 40)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	banner.add_theme_constant_override("outline_size", 8)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.position.y = 90.0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(banner)
	runner.ticked.connect(_on_ticked)


func _on_ticked(events: Array[GameEvent]) -> void:
	var text: String = EventLook.banner_for(events)
	if text != "":
		show_banner(text)
	for e: GameEvent in events:
		if e.type == SerpentEvent.EVENT_CRATE_SWALLOWED and e.data.has("position"):
			_puffs.append({"pos": _to_vector(e.data["position"]), "left": PUFF_SECONDS})


func show_banner(text: String) -> void:
	banner.text = text
	banner.visible = true
	_banner_left = EventLook.BANNER_SECONDS


func _process(delta: float) -> void:
	if _banner_left > 0.0:
		_banner_left -= delta
		banner.visible = _banner_left > 0.0
	for puff: Dictionary in _puffs:
		puff["left"] = float(puff["left"]) - delta
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return float(p["left"]) > 0.0)
	queue_redraw()


func _to_vector(v: Variant) -> Vector2:
	if v is Vector2:
		return v
	if v is Array and v.size() == 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO


func _draw() -> void:
	if runner == null or runner.voyage == null:
		return
	var state: VoyageState = runner.voyage.get_state()
	var tick_pos: float = float(state.tick) + runner.alpha()
	var px: float = float(ViewConstants.TILE_PX)
	_draw_event(state, tick_pos, px)
	_draw_bottles(state, tick_pos, px)
	_draw_glints(state, tick_pos, px)
	for puff: Dictionary in _puffs:
		var f: float = 1.0 - float(puff["left"]) / PUFF_SECONDS
		draw_circle(Vector2(puff["pos"]) * px, px * (0.3 + 0.5 * f), Color(0.8, 1, 0.8, 0.6 * (1.0 - f)))


func _draw_event(state: VoyageState, tick_pos: float, px: float) -> void:
	var e: VoyageEvent = state.event
	if e == null or not e.is_active():
		return
	if e.kind == VoyageEvent.KIND_FOG_BANK:
		var centre: Vector2 = (Vector2(e.params["cell"]) + Vector2(0.5, 0.5)) * px
		var radius: float = float(e.params["radius"]) * px
		for i: int in 4:
			draw_circle(centre, radius * (1.0 - 0.18 * float(i)),
				Color(FOG_COLOR, FOG_COLOR.a * 0.45))
	elif e.kind == VoyageEvent.KIND_TAILWIND:
		for lane: Dictionary in e.params["lanes"]:
			var from: Vector2 = (Vector2(lane["from"]) + Vector2(0.5, 0.5)) * px
			var to: Vector2 = (Vector2(lane["to"]) + Vector2(0.5, 0.5)) * px
			var dir: Vector2 = (to - from).normalized()
			for f: float in EventLook.streak_fractions(tick_pos):
				var at: Vector2 = from.lerp(to, f)
				draw_line(at - dir * 10.0, at + dir * 10.0, STREAK_COLOR, 3.0)
	elif e.kind == VoyageEvent.KIND_SERPENT:
		var pos: Vector2 = e.params["pos"]
		if not Visibility.can_see(state, runner.player_captain_id, pos):
			return
		var head: Vector2 = pos * px
		for i: int in 3:
			var hump: Vector2 = head - Vector2(float(i + 1) * 14.0, 0.0)
			draw_arc(hump, 10.0, PI, TAU, 12, SERPENT_COLOR, 5.0)
		draw_circle(head, 9.0, SERPENT_COLOR)
		draw_circle(head + Vector2(3, -3), 2.0, Color.WHITE)


func _draw_bottles(state: VoyageState, tick_pos: float, px: float) -> void:
	for b: Bottle in state.bottles:
		if not Visibility.is_revealed(state, runner.player_captain_id, b.tile):
			continue
		var at: Vector2 = (Vector2(b.tile) + Vector2(0.5, 0.5 + EventLook.bottle_bob(tick_pos, b.id))) * px
		if b.for_captain_id == runner.player_captain_id:
			draw_arc(at, 15.0, 0.0, TAU, 20, Color(1, 1, 0.6, 0.5), 2.0)
		draw_rect(Rect2(at + Vector2(-4, -2), Vector2(8, 11)), Color(0.55, 0.85, 0.7, 0.9))
		draw_rect(Rect2(at + Vector2(-2, -8), Vector2(4, 6)), Color(0.7, 0.9, 0.8, 0.9))
		draw_rect(Rect2(at + Vector2(-2, -10), Vector2(4, 2)), Color(0.6, 0.4, 0.2))


func _draw_glints(state: VoyageState, tick_pos: float, px: float) -> void:
	for ship: Ship in state.ships:
		if not EventLook.glints(state, ship.captain_id):
			continue
		if ship.captain_id != runner.player_captain_id \
				and not Visibility.can_see(state, runner.player_captain_id, ship.position):
			continue
		var at: Vector2 = runner.smoothed_position(ship.id) * px
		var r: float = EventLook.glint_radius(tick_pos) * px
		draw_arc(at, r, 0.0, TAU, 28, Color(GLINT_COLOR, 0.35 + 0.45 * EventLook.glint_pulse(tick_pos)), 3.0)
		for i: int in 3:
			var a: float = tick_pos * 0.08 + float(i) * TAU / 3.0
			draw_circle(at + Vector2(cos(a), sin(a)) * r, 3.0, GLINT_COLOR)
