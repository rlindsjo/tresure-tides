extends Node2D
## Capture scene: the interactive harbour with the panel open on a lumber camp
## that is being upgraded (progress bar, collect button). Check with:
##   CAPTURE_NO_FREEZE_CHECK=1 tools/capture.sh res://presentation/capture/harbour_panel_preview.tscn 5 captures/harbour_panel

const NOW: int = 100000


func _ready() -> void:
	RenderingServer.set_default_clear_color(HarbourView.SEA)
	var s := HarbourState.new_game()
	s.gold = 342
	s.wood = 87
	s.fish = 12
	s.last_seen = NOW
	var lumber := HarbourBuilding.new()
	lumber.id = BuildingData.LUMBER_CAMP
	lumber.plot = 2
	lumber.level = 1
	lumber.since = NOW - 1000
	lumber.upgrade_to = 2
	lumber.ready_at = NOW + 80
	s.buildings[lumber.id] = lumber
	var screen := HarbourScreen.new()
	add_child(screen)
	screen.clock = func() -> int: return NOW
	screen.setup(s)
	screen.view.scale = Vector2(1.2, 1.2)
	screen.view.position = Vector2(64.0, 0.0)
	screen.select_plot(2)
