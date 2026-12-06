class_name ReplayCapture
extends Node
## Capture scene: plays a replay file with the HUD on and the camera following
## the selected player ship (the first one, slot 0, until the HUD selects another)
## at zoom 1; it plays fleet replays too (replay=res://tests/replays/m2b_fleet.json). User args after `--`:
##   replay=res://tests/replays/m1_generated_map.json  replay to play
##   speed=4        ticks per frame (1 to 8; the capture runs at 20 fps)
##   start_tick=0   fast-forward silently to this tick before the first frame
##   zoom=1         camera zoom, 0.5 to 2 (CameraClamp.ZOOM_MIN to ZOOM_MAX), decimals allowed
##   fog_style=mist  fog look: mist, chart or storm (default: FogStyle.DEFAULT)
## Example:
##   tools/capture.sh res://presentation/capture/replay_capture.tscn 330 "" start_tick=600 speed=5

const DEFAULT_REPLAY: String = "res://tests/replays/m1_generated_map.json"
const DEFAULT_SPEED: int = 4

var scene: VoyageScene


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var parsed: Dictionary = parse_args(OS.get_cmdline_user_args())
	if parsed.has("error"):
		push_error("replay_capture: %s" % parsed["error"])
		get_tree().quit(1)
		return
	var args: Dictionary = parsed["args"]
	var replay: Replay = load_replay(args["replay"])
	if replay == null:
		push_error("replay_capture: cannot load the replay")
		get_tree().quit(1)
		return
	if args["fog_style"] != "":
		FogStyle.current = FogStyle.parse(args["fog_style"]) as FogStyle.Kind
	var voyage: Voyage = Voyage.create(replay.build_map(), replay.sim_seed,
			replay.duration_seconds, replay.ship_classes)
	if voyage == null:
		push_error("replay_capture: cannot create the voyage")
		get_tree().quit(1)
		return
	scene = VoyageScene.new()
	add_child(scene)
	scene.setup(voyage, ReplayCommandSource.new(replay))
	scene.runner.speed = float(args["speed"])
	var start_tick: int = args["start_tick"]
	for i: int in start_tick:
		scene.runner.step_once()
	# Skipped ticks leave stale toasts and a stale camera: reset both.
	for toast: Node in scene.view.get_children():
		if toast is ToastLayer:
			for label: Node in toast.get_children():
				label.queue_free()
	scene.view.camera.recentre()
	if args["zoom"] != 1.0:
		scene.view.camera.zoom_about(args["zoom"] / scene.view.camera.zoom.x,
				get_viewport().get_visible_rect().size * 0.5)
		scene.view.camera.recentre()  # zooming stops following; follow the ship again


## Parses "key=value" user args. Returns {"args": {replay: String, speed: int,
## start_tick: int, fog_style: String}} with defaults filled in, or {"error": text} for an unknown
## key, a malformed argument, a non-integer or out-of-range speed (1 to 8) or a
## negative or non-integer start_tick.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = {"replay": DEFAULT_REPLAY, "speed": DEFAULT_SPEED, "start_tick": 0,
			"fog_style": "", "zoom": 1.0}
	for arg: String in args:
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() != 2 or not out.has(parts[0]):
			return {"error": "unknown or malformed argument '%s' (use replay=, speed=, start_tick=, fog_style=, zoom=)" % arg}
		var key: String = parts[0]
		var value: String = parts[1]
		if key == "replay":
			out[key] = value
			continue
		if key == "zoom":
			if not value.is_valid_float() or value.length() > 9:
				return {"error": "zoom must be a number, got '%s'" % value}
			var z: float = float(value)
			if z < CameraClamp.ZOOM_MIN or z > CameraClamp.ZOOM_MAX:
				return {"error": "zoom must be %s to %s, got '%s'" % [CameraClamp.ZOOM_MIN, CameraClamp.ZOOM_MAX, value]}
			out[key] = z
			continue
		if key == "fog_style":
			if FogStyle.parse(value) < 0:
				return {"error": "fog_style must be mist, chart or storm, got '%s'" % value}
			out[key] = value
			continue
		if not value.is_valid_int() or value.length() > 9:
			return {"error": "%s must be a whole number, got '%s'" % [key, value]}
		var number: int = int(value)
		if key == "speed" and (number < 1 or number > VoyageRunner.MAX_STEPS_PER_FRAME):
			return {"error": "speed must be 1 to %d, got %d" % [VoyageRunner.MAX_STEPS_PER_FRAME, number]}
		if key == "start_tick" and (number < 0 or value.begins_with("+")):
			return {"error": "start_tick must be 0 or more, got '%s'" % value}
		out[key] = number
	return {"args": out}


static func load_replay(path: String) -> Replay:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Replay.from_dict(parsed) if parsed is Dictionary else null
