class_name Main
extends Node
## Playtest entry: debug start panel -> voyage -> end overlay -> start panel,
## or start panel -> harbour -> start panel. Rivals are AI captains (M3-T11);
## the real mode picker is M4. The save is loaded on start, and written after
## every harbour change, on leaving the harbour and on app pause or quit. What
## happened while the player was away shows when the harbour is next on screen.
## A voyage takes its bonuses (and the crew's fish) from the harbour and is
## credited to it when it ends; an abandoned voyage credits nothing.

## Folder of the save file; tests override it before adding the node.
var save_dir: String = "user://"
var harbour: HarbourSession
var start_panel: StartPanel
var voyage_scene: VoyageScene
var end_overlay: EndOverlay
var harbour_screen: HarbourScreen
## One for the session, so muting survives voyages and the start panel.
var audio := AudioDirector.new(NullAudioPlayer.new())

## Present only when real sound plays (not headless, not a capture run).
var audio_host: AudioHost

## The running voyage's HarbourSession plan and serial, for crediting it.
var _plan: Dictionary = {}
var _serial: int = 0


func _ready() -> void:
	if real_audio_wanted():
		audio_host = AudioHost.new(audio)
		audio_host.name = "AudioHost"
		add_child(audio_host)
		audio.player = SfxCuePlayer.new(audio_host)
		audio.scheduler = func(delay: float, cue: String) -> void:
			get_tree().create_timer(delay).timeout.connect(audio.play.bind(cue))
	harbour = HarbourSession.open(save_dir, HarbourScreen.system_now())
	show_start()


## Real sound plays only in a normal run: headless tests and Movie Maker
## captures stay silent.
static func real_audio_wanted() -> bool:
	return DisplayServer.get_name() != "headless" \
			and not OS.get_cmdline_args().has("--write-movie")


func _notification(what: int) -> void:
	if harbour == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		harbour.pause(HarbourScreen.system_now())
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		harbour.resume(HarbourScreen.system_now())
		if harbour_screen != null:
			harbour_screen.show_away(harbour.take_away())


## Drops any voyage, overlay or harbour screen and shows the start panel.
func show_start() -> void:
	_clear_voyage()
	start_panel = StartPanel.new(audio)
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
	harbour_screen.show_away(harbour.take_away())
	harbour_screen.changed.connect(harbour.save)
	harbour_screen.back_requested.connect(_on_harbour_back)


## Starts a voyage on the generated map for `seed_value` (also its sim seed).
func start_voyage(captain_count: int, minutes: int, seed_value: int) -> void:
	var mode: int = VoyageMode.from_seconds(float(minutes * 60))
	if mode < 0:
		start_panel.show_error("No voyage mode lasts %d minutes." % minutes)
		return
	var sloops: Array[int] = []
	for i: int in captain_count:
		sloops.append(ShipClass.Kind.SLOOP)
	var plan: Dictionary = harbour.plan_voyage(mode, HarbourScreen.system_now())
	var ai_voyage: AiVoyage = AiVoyage.create_from_seed(seed_value, seed_value,
			captain_count, VoyageMode.seconds(mode), sloops,
			VoyageSetup.default_setup(captain_count), plan["bonuses"])
	if ai_voyage == null:
		start_panel.show_error("No map for seed %d. Try another seed." % seed_value)
		return
	# Only now that the voyage exists does it cost anything.
	_plan = plan
	_serial = harbour.commit_voyage(plan)
	start_panel.queue_free()
	start_panel = null
	voyage_scene = VoyageScene.new()
	voyage_scene.name = "VoyageScene"
	add_child(voyage_scene)
	voyage_scene.setup(ai_voyage.voyage, null, ai_voyage, CosmeticLook.ship_look(harbour.state), audio)
	voyage_scene.hud.new_voyage_requested.connect(show_start)
	voyage_scene.runner.ended.connect(_on_ended)


func _on_ended(result: VoyageResult) -> void:
	audio.voyage_ended(result, voyage_scene.runner.player_captain_id)
	var slots: Dictionary = {}
	for captain: Captain in voyage_scene.runner.voyage.get_state().captains:
		slots[captain.id] = captain.slot
	end_overlay = EndOverlay.new()
	end_overlay.name = "EndOverlay"
	add_child(end_overlay)
	var state: VoyageState = voyage_scene.runner.voyage.get_state()
	var mode: String = VoyageMode.name_of(VoyageMode.from_seconds(
			float(state.duration_ticks) / SimConstants.TICKS_PER_SECOND))
	var credit: Dictionary = harbour.credit_voyage(result, _serial, HarbourScreen.system_now())
	if not credit.is_empty():
		credit["fed"] = _plan["fed"]
		credit["crew_ate"] = _plan["fish"]
		credit["crew_cost"] = _plan["crew_cost"]
	end_overlay.setup(result, slots, voyage_scene.runner.player_captain_id, mode, credit)
	end_overlay.new_voyage_requested.connect(show_start)
	end_overlay.harbour_requested.connect(show_harbour)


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
