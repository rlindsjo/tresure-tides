func f():
	var a = randf()
	var b = randi()
	var c = randf_range(0.0, 1.0)
	var d = randi_range(0, 3)
	var e = randfn(0.0, 1.0)
	seed(4)
	var ok = rng.randf()
