class_name BattleLayer
extends Node2D
## Paint balls in flight (shooter colour, short trail), splash and coloured mist
## on hits and misses, and dropped crates bobbing with a fade in their last 3 s.
## Reads state and events only. Things the player cannot see are not drawn.

const BALL_RADIUS: float = 7.0
const TRAIL_STEPS: int = 5
const TRAIL_TICKS: float = 1.2
const WATER_COLOR: Color = Color(0.85, 0.95, 1.0)
const MIST_LIFETIME: float = 0.9
const SPLASH_LIFETIME: float = 0.6

var runner: VoyageRunner
var art: VoyageArt


func bind(new_runner: VoyageRunner, new_art: VoyageArt) -> void:
	runner = new_runner
	art = new_art
	z_index = ViewConstants.Z_SHIPS + 1
	runner.ticked.connect(_on_ticked)


func _process(_delta: float) -> void:
	queue_redraw()


func _on_ticked(events: Array[GameEvent]) -> void:
	var state: VoyageState = runner.voyage.get_state()
	for fx: Dictionary in BattleEffects.plan(events, state):
		var pos: Vector2 = fx["pos"]
		if not Visibility.can_see(state, runner.player_captain_id, pos):
			continue
		var colour: Color = WATER_COLOR if int(fx["slot"]) < 0 \
			else ViewConstants.slot_color(int(fx["slot"]))
		add_child(_make_burst(fx["kind"] == BattleEffects.KIND_MIST, pos, colour))


func _make_burst(mist: bool, tiles: Vector2, colour: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = tiles * float(ViewConstants.TILE_PX)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 14 if mist else 8
	p.lifetime = MIST_LIFETIME if mist else SPLASH_LIFETIME
	p.direction = Vector2(0, -1)
	p.spread = 180.0 if mist else 60.0
	p.initial_velocity_min = 20.0 if mist else 40.0
	p.initial_velocity_max = 70.0 if mist else 90.0
	p.gravity = Vector2.ZERO if mist else Vector2(0, 160)
	p.scale_amount_min = 4.0 if mist else 2.5
	p.scale_amount_max = 9.0 if mist else 4.5
	p.color = colour if mist else WATER_COLOR
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)
	return p


func _draw() -> void:
	if runner == null or runner.voyage == null:
		return
	var state: VoyageState = runner.voyage.get_state()
	var tick_pos: float = float(state.tick) + runner.alpha()
	var px_per_tile: float = float(ViewConstants.TILE_PX)
	for crate: DroppedCrate in state.dropped:
		if not Visibility.can_see(state, runner.player_captain_id, crate.position):
			continue
		var bob: float = sin(tick_pos * 0.25 + float(crate.id)) * 3.0
		var tex: Texture2D = art.crate_texture(crate.kind)
		var a: float = BattleEffects.crate_alpha(crate.expires_tick, state.tick)
		var at: Vector2 = crate.position * px_per_tile + Vector2(0, bob)
		draw_texture(tex, at - tex.get_size() * 0.5, Color(1, 1, 1, a))
	for ball: PaintBall in state.balls:
		var captain: Captain = state.get_captain(ball.shooter_captain_id)
		var colour: Color = ViewConstants.slot_color(captain.slot if captain != null else 0)
		var here: Vector2 = BattleEffects.ball_position(ball, tick_pos)
		if ball.shooter_captain_id != runner.player_captain_id \
				and not Visibility.can_see(state, runner.player_captain_id, here):
			continue
		for i: int in range(TRAIL_STEPS, 0, -1):
			var back: Vector2 = BattleEffects.ball_position(ball,
				tick_pos - TRAIL_TICKS * float(i)) * px_per_tile
			var f: float = 1.0 - float(i) / float(TRAIL_STEPS + 1)
			draw_circle(back, BALL_RADIUS * f * 0.8, Color(colour, 0.45 * f))
		var px: Vector2 = here * px_per_tile
		draw_circle(px, BALL_RADIUS + 1.5, Color(0, 0, 0, 0.5))
		draw_circle(px, BALL_RADIUS, colour)
		draw_circle(px + Vector2(-2, -2), BALL_RADIUS * 0.35, Color(1, 1, 1, 0.8))
