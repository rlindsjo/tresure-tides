extends Node
## Capture scene: the end overlay on the result of the default replay.
##   tools/capture.sh res://presentation/capture/end_overlay_preview.tscn 3

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var replay: Replay = ReplayCapture.load_replay(ReplayCapture.DEFAULT_REPLAY)
	replay.run()
	var state: VoyageState = replay.create_voyage().get_state()
	var slots: Dictionary = {}
	for captain: Captain in state.captains:
		slots[captain.id] = captain.slot
	var overlay := EndOverlay.new()
	add_child(overlay)
	overlay.setup(replay.result, slots, state.captain_for_slot(0).id)
