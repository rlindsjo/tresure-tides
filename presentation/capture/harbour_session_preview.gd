extends Node
## Scripted capture of one harbour session, driven by the real Main class.
## Fake time: `_now` (whole Unix seconds) is the harbour screen's clock. It starts
## at the real time, and HarbourState.advance never moves backwards, so the real
## system_now() calls Main makes (plan, commit, credit) are harmless. The save is
## written to a capture-only folder, never to the player's save.
##
## Schedule (frame: stage; frames count from 1 in _process):
##   5    show_harbour; select free plot 1
##   40   build a lumber camp on plot 1 (0 s build, so done at once)
##   80   _now += 2 h; select plot 1 again
##   120  collect the wood the camp made
##   150  buy and set a red flag and a blue sail; show the flags panel
##   185  show_start; start_voyage(4 captains, 5 minutes, seed 14)
##   186-245 the voyage draws with the custom flag and sail
##   246  give the player's captain banked stock; step the voyage to its end
##   247-285 end overlay with the credit and the Harbour button
##   286  show_harbour with the credited stock
## Check with:
##   CAPTURE_NO_FREEZE_CHECK=1 tools/capture.sh res://presentation/capture/harbour_session_preview.tscn 300 captures/harbour_session

const PLOT: int = 1
const TWO_HOURS: int = 7200
const MAX_TICKS: int = 7000
const SAVE_FOLDER: String = "treasure_tides_capture_save"

var main: Main
var _frame: int = 0
var _now: int = 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(HarbourView.SEA)
	_now = HarbourScreen.system_now()
	main = Main.new()
	main.name = "Main"
	main.save_dir = _fresh_save_folder()
	add_child(main)
	var state: HarbourState = main.harbour.state
	state.gold = 500
	state.wood = 200
	state.fish = 100
	state.last_seen = _now


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		5:
			_stage_show_harbour()
		40:
			_stage_build()
		80:
			_stage_two_hours_later()
		120:
			_stage_collect()
		150:
			_stage_cosmetics()
		185:
			_stage_start_voyage()
		186:
			print("frame 186: voyage running with the custom flag and sail")
		246:
			_stage_finish_voyage()
		247:
			print("frame 247: end overlay with the credit")
		286:
			_stage_harbour_after_credit()


func _stage_show_harbour() -> void:
	print("frame 5: show harbour, select plot %d" % PLOT)
	main.show_harbour()
	if not _check(main.harbour_screen != null, "harbour screen not shown"):
		return
	_attach_clock()
	_check(_harbour().building_on_plot(PLOT) == null, "plot %d is not free" % PLOT)
	main.harbour_screen.select_plot(PLOT)
	_check(main.harbour_screen.build_panel.visible, "build panel not shown for plot %d" % PLOT)


func _stage_build() -> void:
	if main.harbour_screen == null:
		return
	print("frame 40: build lumber camp on plot %d" % PLOT)
	main.harbour_screen._build(BuildingData.LUMBER_CAMP)
	var camp: HarbourBuilding = _harbour().building_on_plot(PLOT)
	if not _check(camp != null and camp.id == BuildingData.LUMBER_CAMP,
			"lumber camp not present on plot %d" % PLOT):
		return
	if camp.is_busy():
		print("frame 40: lumber camp is building (target level %d)" % camp.upgrade_to)
	else:
		print("frame 40: lumber camp done at level %d" % camp.level)


func _stage_two_hours_later() -> void:
	if main.harbour_screen == null:
		return
	_now += TWO_HOURS
	print("frame 80: two hours later; select plot %d again" % PLOT)
	main.harbour_screen.select_plot(PLOT)
	var camp: HarbourBuilding = _harbour().building_on_plot(PLOT)
	_check(camp != null and camp.level >= 1 and not camp.is_busy(),
			"lumber camp not finished after two hours")


func _stage_collect() -> void:
	if main.harbour_screen == null:
		return
	var wood_before: int = _harbour().wood
	main.harbour_screen._collect(BuildingData.LUMBER_CAMP)
	var gained: int = _harbour().wood - wood_before
	print("frame 120: collected %d wood" % gained)
	_check(gained > 0, "collect gave no wood")


func _stage_cosmetics() -> void:
	if main.harbour_screen == null:
		return
	print("frame 150: buy and set a red flag and a blue sail; show flags")
	var screen: HarbourScreen = main.harbour_screen
	screen._cosmetic(CosmeticLook.ACT_BUY, "red_flag", -1)
	screen._cosmetic(CosmeticLook.ACT_SELECT, "red_flag", -1)
	screen._cosmetic(CosmeticLook.ACT_BUY, "blue_sail", -1)
	screen._cosmetic(CosmeticLook.ACT_SELECT, "blue_sail", -1)
	screen.show_cosmetics()
	var s: HarbourState = _harbour()
	_check(s.flag == "red_flag" and s.sail == "blue_sail",
			"flag or sail not set (flag %s, sail %s)" % [s.flag, s.sail])


func _stage_start_voyage() -> void:
	print("frame 185: start voyage: 4 captains, 5 minutes, seed 14")
	main.show_start()
	main.start_voyage(4, 5, 14)
	_check(main.voyage_scene != null and main.voyage_scene.runner != null,
			"voyage did not start")


func _stage_finish_voyage() -> void:
	if main.voyage_scene == null:
		_check(false, "no voyage to finish")
		return
	var runner: VoyageRunner = main.voyage_scene.runner
	var sim: VoyageState = runner.voyage.get_state()
	var player: Captain = sim.get_captain(runner.player_captain_id)
	if not _check(player != null, "no player captain in the voyage"):
		return
	player.banked_gold += 30
	player.banked_wood += 20
	player.banked_fish += 10
	var h: HarbourState = _harbour()
	var stock_before: int = h.gold + h.wood + h.fish
	var credited_before: int = h.last_credited_serial
	var steps: int = 0
	while not runner.voyage.get_state().ended and steps < MAX_TICKS:
		runner.step_once()
		steps += 1
	print("frame 246: voyage ended after %d ticks" % steps)
	if not _check(runner.voyage.get_state().ended, "voyage did not end in %d ticks" % MAX_TICKS):
		return
	_check(main.end_overlay != null, "end overlay not shown")
	_check(h.last_credited_serial > credited_before, "voyage result was not credited")
	var stock_after: int = h.gold + h.wood + h.fish
	_check(stock_after > stock_before, "credit did not raise the stock (%d -> %d)"
			% [stock_before, stock_after])


func _stage_harbour_after_credit() -> void:
	print("frame 286: harbour with the credited stock")
	main.show_harbour()
	if not _check(main.harbour_screen != null, "harbour screen not shown after the voyage"):
		return
	_attach_clock()
	var h: HarbourState = _harbour()
	print("frame 286: stock gold %d, wood %d, fish %d" % [h.gold, h.wood, h.fish])


func _attach_clock() -> void:
	main.harbour_screen.clock = func() -> int: return _now


func _harbour() -> HarbourState:
	return main.harbour.state


## Prints and reports a failed check; returns whether it passed.
func _check(ok: bool, what: String) -> bool:
	if not ok:
		var message: String = "STEP FAILED: %s" % what
		push_error(message)
		print(message)
	return ok


## An empty folder for this capture only; old files in it are removed.
func _fresh_save_folder() -> String:
	var folder: String = OS.get_cache_dir().path_join(SAVE_FOLDER) + "/"
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("could not create %s" % folder)
	var dir: DirAccess = DirAccess.open(folder)
	if dir != null:
		for file_name: String in dir.get_files():
			if dir.remove(file_name) != OK:
				push_error("could not remove %s" % file_name)
	return folder
