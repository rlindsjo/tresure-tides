extends Node2D
## Capture scene: the interactive harbour. User arg `view`:
##   busy (default) the panel on a lumber camp being upgraded (progress, collect)
##   free           the panel on a free plot (all six options, some unaffordable)
##   away           the "While you were away" box
## Check with:
##   CAPTURE_NO_FREEZE_CHECK=1 tools/capture.sh res://presentation/capture/harbour_panel_preview.tscn 40 captures/harbour_panel view=free

const NOW: int = 100000


func _ready() -> void:
	RenderingServer.set_default_clear_color(HarbourView.SEA)
	var view: String = "busy"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("view="):
			view = arg.trim_prefix("view=")
	var s := HarbourState.new_game()
	s.gold = 16 if view == "free" else 342
	s.wood = 14 if view == "free" else 87
	s.fish = 0 if view == "free" else 12
	s.last_seen = NOW - 3600 if view == "away" else NOW
	if view != "free":
		var lumber := HarbourBuilding.new()
		lumber.id = BuildingData.LUMBER_CAMP
		lumber.plot = 2
		lumber.level = 1
		lumber.since = s.last_seen - 1000
		lumber.upgrade_to = 2
		lumber.ready_at = NOW - 1800 if view == "away" else NOW + 80
		s.buildings[lumber.id] = lumber
	# Before the screen advances the state.
	var away: HarbourAway = HarbourAway.since(s, NOW)
	var screen := HarbourScreen.new()
	add_child(screen)
	screen.clock = func() -> int: return NOW
	screen.setup(s)
	screen.select_plot(1 if view == "free" else 2)
	screen.show_away(away)
