class_name Main
extends Node
## Playtest entry: debug start panel -> voyage -> end overlay -> start panel.
## Rivals sit at home with no commands (M2); the real mode picker is M4.

var start_panel: StartPanel
var voyage_scene: VoyageScene
var end_overlay: EndOverlay


func _ready() -> void:
	show_start()


## Drops any voyage or overlay and shows the start panel.
func show_start() -> void:
	_clear_voyage()
	start_panel = StartPanel.new()
	start_panel.name = "StartPanel"
	start_panel.start_requested.connect(start_voyage)
	add_child(start_panel)


## Starts a voyage on the generated map for `seed_value` (also its sim seed).
func start_voyage(captain_count: int, minutes: int, seed_value: int) -> void:
	var sloops: Array[int] = []
	for i: int in captain_count:
		sloops.append(ShipClass.Kind.SLOOP)
	var voyage: Voyage = Voyage.create_from_seed(seed_value, seed_value, captain_count,
			float(minutes * 60), sloops)
	if voyage == null:
		start_panel.show_error("No map for seed %d. Try another seed." % seed_value)
		return
	start_panel.queue_free()
	start_panel = null
	voyage_scene = VoyageScene.new()
	voyage_scene.name = "VoyageScene"
	add_child(voyage_scene)
	voyage_scene.setup(voyage, null)
	voyage_scene.hud.new_voyage_requested.connect(show_start)
	voyage_scene.runner.ended.connect(_on_ended)


func _on_ended(result: VoyageResult) -> void:
	var slots: Dictionary = {}
	for captain: Captain in voyage_scene.runner.voyage.get_state().captains:
		slots[captain.id] = captain.slot
	end_overlay = EndOverlay.new()
	end_overlay.name = "EndOverlay"
	add_child(end_overlay)
	end_overlay.setup(result, slots, voyage_scene.runner.player_captain_id)
	end_overlay.new_voyage_requested.connect(show_start)


func _clear_voyage() -> void:
	for node: Node in [start_panel, voyage_scene, end_overlay]:
		if node != null and is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	start_panel = null
	voyage_scene = null
	end_overlay = null
