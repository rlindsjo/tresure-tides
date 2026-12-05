func g():
	var a = Node2D.new()
	var t = Timer.new()
	add_child(t)
	var v = get_viewport()
	var w: Viewport
	var st: SceneTree
	var win: Window
	var ml: MainLoop
	var f = Engine.get_main_loop()
	var p = Engine.get_physics_frames()
	Engine.time_scale = 2.0
	var par = get_parent()
	queue_free()
	var c = Callable(Time)
	var name = OS.get_name()
	var x = Input
	var m = InputMap.get_actions()
	var ev: InputEventMouseButton
