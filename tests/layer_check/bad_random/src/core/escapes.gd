func g(arr: Array):
	arr.shuffle()
	var x = arr.pick_random()
	var y = @GlobalScope.randi()
	var z = @GlobalScope.randf_range(0.0, 1.0)
	var cb = Callable(randf)
	var r = randi
	randomize()
	var s = rand_from_seed(3)
	var ok = rng.seed
	var ok2 = rng.randomize
