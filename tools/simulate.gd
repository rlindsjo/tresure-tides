extends SceneTree
# AI-vs-AI voyage simulation. Run through tools/simulate.sh; arguments after "--":
#   --voyages N (per mode, default 20)  --seed S  --difficulty easy|normal|hard
#   --modes 5,10,15 (minutes)  --captains N (default 4)  --personalities a,b,c,d


func _init() -> void:
	var cfg: Dictionary = Simulation.parse_args(OS.get_cmdline_user_args())
	if cfg.has("error"):
		printerr("simulate: ", cfg["error"])
		quit(2)
		return
	print(Simulation.run(cfg))
	quit(0)
