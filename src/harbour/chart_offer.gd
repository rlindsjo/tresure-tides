class_name ChartOffer
extends RefCounted
## The charts offered at the harbour (spec M5 "Charts"): 2, or 3 with a Map maker.
## Plain ints in, plain dictionaries out, so the harbour needs neither the profile
## nor `src/ai`. Same inputs give the same charts; a new `chart_counter` new ones.

## Mixes the counter into the seed (a prime, as in the spec).
const COUNTER_PRIME: int = 7919
## Seeds are drawn in 0..SEED_MAX.
const SEED_MAX: int = 2147483647
const MIN_CAPTAINS: int = 3
const MAX_CAPTAINS: int = 4


## Each chart is {map_seed, sim_seed, mode, captains}. Per chart the draws are, in
## order: map seed, sim seed, mode (from the modes not offered yet, so offered modes
## differ; the third chart takes the remaining one), captains (3 or 4).
static func offers(chart_seed: int, chart_counter: int, map_maker_level: int) -> Array[Dictionary]:
	var rng := SeededRandom.new(chart_seed + chart_counter * COUNTER_PRIME)
	var count: int = 3 if map_maker_level >= 1 else 2
	var modes: Array[int] = VoyageMode.ALL.duplicate()
	var out: Array[Dictionary] = []
	for i: int in count:
		var map_seed: int = rng.randi_range(0, SEED_MAX)
		var sim_seed: int = rng.randi_range(0, SEED_MAX)
		var mode: int = modes.pop_at(rng.randi_range(0, modes.size() - 1))
		var captains: int = rng.randi_range(MIN_CAPTAINS, MAX_CAPTAINS)
		out.append({"map_seed": map_seed, "sim_seed": sim_seed, "mode": mode,
			"captains": captains})
	return out
