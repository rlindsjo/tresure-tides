extends Node2D
## Capture scene: the harbour view with a mid-game state (buildings at several
## levels, one under first construction, a statue). Check with:
##   CAPTURE_NO_FREEZE_CHECK=1 tools/capture.sh res://presentation/capture/harbour_preview.tscn 5 captures/harbour


func _ready() -> void:
	RenderingServer.set_default_clear_color(HarbourView.SEA)
	var s := HarbourState.new_game()
	s.gold = 342
	s.wood = 87
	s.fish = 12
	var plan: Array = [[BuildingData.DOCK, 0, 2], [BuildingData.SHIPYARD, 1, 1],
		[BuildingData.LUMBER_CAMP, 2, 3], [BuildingData.FISHERY, 3, 2],
		[BuildingData.LIGHTHOUSE, 4, 2], [BuildingData.TAVERN, 5, 0]]
	for p: Array in plan:
		var b := HarbourBuilding.new()
		b.id = p[0]
		b.plot = p[1]
		b.level = p[2]
		if b.level == 0:
			b.upgrade_to = 1
			b.ready_at = 100
		s.buildings[b.id] = b
	s.statues[7] = "anchor_statue"
	var view := HarbourView.new()
	add_child(view)
	view.setup(s)
	view.scale = Vector2(1.2, 1.2)  # 960 x 600 design space into the 1280 x 720 frame
	view.position = Vector2(64.0, 0.0)
