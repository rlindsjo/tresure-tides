class_name ReplayCapture
extends Node
## Capture scene: plays a replay file with the HUD on and the camera following
## the player (slot 0) at zoom 1. User args after `--`:
##   replay=res://tests/replays/m1_generated_map.json  replay to play
##   speed=4        ticks per frame (1 to 8; the capture runs at 20 fps)
##   start_tick=0   fast-forward silently to this tick before the first frame
## Example:
##   tools/capture.sh res://presentation/capture/replay_capture.tscn 330 "" start_tick=600 speed=5

const DEFAULT_REPLAY: String = "res://tests/replays/m1_generated_map.json"
const DEFAULT_SPEED: int = 4

var scene: VoyageScene


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var args: Dictionary = parse_args(OS.get_cmdline_user_args())
	var replay: Replay = load_replay(str(args.get("replay", DEFAULT_REPLAY)))
	if replay == null:
		push_error("replay_capture: cannot load the replay")
		get_tree().quit(1)
		return
	var voyage: Voyage = Voyage.create(replay.build_map(), replay.sim_seed,
			replay.duration_seconds, replay.ship_classes)
	if voyage == null:
		push_error("replay_capture: cannot create the voyage")
		get_tree().quit(1)
		return
	scene = VoyageScene.new()
	add_child(scene)
	scene.setup(voyage, ReplayCommandSource.new(replay))
	scene.runner.speed = clampf(float(args.get("speed", DEFAULT_SPEED)), 1.0,
			float(VoyageRunner.MAX_STEPS_PER_FRAME))
	var start_tick: int = int(args.get("start_tick", 0))
	for i: int in start_tick:
		scene.runner.step_once()
	# Skipped ticks leave stale toasts and a stale camera: reset both.
	for toast: Node in scene.view.get_children():
		if toast is ToastLayer:
			for label: Node in toast.get_children():
				label.queue_free()
	scene.view.camera.recentre()


## "key=value" strings to a dictionary (anything without "=" is ignored).
static func parse_args(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for arg: String in args:
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() == 2:
			out[parts[0]] = parts[1]
	return out


static func load_replay(path: String) -> Replay:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Replay.from_dict(parsed) if parsed is Dictionary else null
