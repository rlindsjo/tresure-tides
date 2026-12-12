extends SceneTree
# AI-vs-AI voyage simulation. Run through tools/simulate.sh; arguments after "--":
#   --voyages N (per mode, default 20)  --seed S  --difficulty easy|normal|hard
#   --modes 5,10,15 (minutes)  --captains N (default 4)  --personalities a,b,c,d
#   --economy (alone): harbour economy model; exit 1 outside 5 to 8 hours


func _init() -> void:
	if OS.get_cmdline_user_args().has("--economy"):
		var eco: Dictionary = EconomySimulation.run_all()
		print(eco["text"])
		quit(0 if bool(eco["ok"]) else 1)
		return
	var cfg: Dictionary = Simulation.parse_args(OS.get_cmdline_user_args())
	if cfg.has("error"):
		printerr("simulate: ", cfg["error"])
		quit(2)
		return
	print(Simulation.run(cfg))
	quit(0)
