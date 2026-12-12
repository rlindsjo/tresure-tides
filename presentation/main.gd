class_name Main
extends Node
## Playtest entry: debug start panel -> voyage -> end overlay -> start panel,
## or start panel -> harbour -> start panel. Rivals are AI captains (M3-T11);
## the real mode picker is M4. The save is loaded on start, and written after
## every harbour change, on leaving the harbour and on app pause or quit.

## Folder of the save file; tests override it before adding the node.
var save_dir: String = "user://"
var harbour: HarbourSession
var start_panel: StartPanel
var voyage_scene: VoyageScene
var end_overlay: EndOverlay
var harbour_screen: HarbourScreen


func _ready() -> void:
	harbour = HarbourSession.open(save_dir, HarbourScreen.system_now())
	show_start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if harbour != null:
			harbour.save()


## Drops any voyage, overlay or harbour screen and shows the start panel.
func show_start() -> void:
	_clear_voyage()
	start_panel = StartPanel.new()
	start_panel.name = "StartPanel"
	start_panel.start_requested.connect(start_voyage)
	start_panel.harbour_requested.connect(show_harbour)
	add_child(start_panel)


func show_harbour() -> void:
	_clear_voyage()
	harbour_screen = HarbourScreen.new()
	harbour_screen.name = "HarbourScreen"
	add_child(harbour_screen)
	harbour_screen.setup(harbour.state)
	harbour_screen.changed.connect(harbour.save)
	harbour_screen.back_requested.connect(_on_harbour_back)


## Starts a voyage on the generated map for `seed_value` (also its sim seed).
func start_voyage(captain_count: int, minutes: int, seed_value: int) -> void:
	var sloops: Array[int] = []
	for i: int in captain_count:
		sloops.append(ShipClass.Kind.SLOOP)
	var ai_voyage: AiVoyage = AiVoyage.create_from_seed(seed_value, seed_value,
			captain_count, float(minutes * 60), sloops,
			VoyageSetup.default_setup(captain_count))
	if ai_voyage == null:
		start_panel.show_error("No map for seed %d. Try another seed." % seed_value)
		return
	start_panel.queue_free()
	start_panel = null
	voyage_scene = VoyageScene.new()
	voyage_scene.name = "VoyageScene"
	add_child(voyage_scene)
	voyage_scene.setup(ai_voyage.voyage, null, ai_voyage)
	voyage_scene.hud.new_voyage_requested.connect(show_start)
	voyage_scene.runner.ended.connect(_on_ended)


func _on_ended(result: VoyageResult) -> void:
	var slots: Dictionary = {}
	for captain: Captain in voyage_scene.runner.voyage.get_state().captains:
		slots[captain.id] = captain.slot
	end_overlay = EndOverlay.new()
	end_overlay.name = "EndOverlay"
	add_child(end_overlay)
	var state: VoyageState = voyage_scene.runner.voyage.get_state()
	var mode: String = VoyageMode.name_of(VoyageMode.from_seconds(
			float(state.duration_ticks) / SimConstants.TICKS_PER_SECOND))
	end_overlay.setup(result, slots, voyage_scene.runner.player_captain_id, mode)
	end_overlay.new_voyage_requested.connect(show_start)


func _on_harbour_back() -> void:
	harbour.save()
	show_start()


func _clear_voyage() -> void:
	for node: Node in [start_panel, voyage_scene, end_overlay, harbour_screen]:
		if node != null and is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	start_panel = null
	voyage_scene = null
	end_overlay = null
	harbour_screen = null
