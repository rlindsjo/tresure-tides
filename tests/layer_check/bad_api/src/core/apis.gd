func f():
	Input.is_action_pressed("x")
	var e: InputEventKey
	Time.get_ticks_msec()
	OS.get_ticks_msec()
	OS.get_unix_time()
	OS.get_system_time_secs()
	get_tree().quit()
	get_node("a")
	var n = $Sprite
	var p: PackedScene
	p.instantiate()
	var s = load("res://x.tscn")
	var t = preload("res://y.scn")
	Engine.get_frames_drawn()
	await foo.bar
	randomize()
	var th = Thread.new()
	var mu: Mutex
	var se: Semaphore
	WorkerThreadPool.add_task(f)
	Performance.get_monitor(0)
	DisplayServer.window_set_title("x")
