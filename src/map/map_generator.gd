class_name MapGenerator
extends RefCounted
## Builds a valid SeaMap from a seed and a captain count (3 or 4).
##
## Each candidate is built from its own seed (the original for the first, then
## seeds derived from it and the attempt number), so the result depends only on
## the arguments. Candidates are checked with MapValidator; the first valid one
## wins. Order of work per candidate: home docks and home islands, islands, distance
## fields, then sites (SitePlacer) balanced for fairness.

const MAX_ATTEMPTS: int = 200
const RETRY_SEED_MAX: int = 0x3FFFFFFFFFFFFFFF


## The map only. Null for an unsupported captain count (or if no candidate
## could be built at all, which is not expected).
static func generate(seed: int, captain_count: int) -> SeaMap:
	return generate_with_report(seed, captain_count).map


## The map and the number of candidates tried. For an unsupported captain count
## the map is null and attempts 0. Otherwise the map is null only if no
## candidate could even be built in MAX_ATTEMPTS tries (not expected); if some
## were built but none validated, it reports an error and returns the last
## built candidate, which is invalid.
## Attempt 1 uses the seed itself; later attempts draw their seeds from a
## SeededRandom started on the seed, so no integer overflow is involved.
static func generate_with_report(seed: int, captain_count: int) -> GeneratedMap:
	var report := GeneratedMap.new()
	if SeaMap.size_for(captain_count) == Vector2i.ZERO:
		return report
	var seeds := SeededRandom.new(seed)
	for attempt: int in range(1, MAX_ATTEMPTS + 1):
		report.attempts = attempt
		var attempt_seed: int = seed if attempt == 1 else seeds.randi_range(0, RETRY_SEED_MAX)
		var candidate: SeaMap = _candidate(seed, captain_count, attempt_seed)
		if candidate != null:
			report.map = candidate
			if MapValidator.validate(candidate).valid:
				return report
	push_error("MapGenerator: no valid map for seed %d after %d attempts" % [seed, MAX_ATTEMPTS])
	return report


## One candidate, or null if some stage found no room. `seed` is stored on the map.
static func _candidate(seed: int, captain_count: int, attempt_seed: int) -> SeaMap:
	var rng := SeededRandom.new(attempt_seed)
	var size: Vector2i = SeaMap.size_for(captain_count)
	var map: SeaMap = SeaMap.create(size.x, size.y)
	map.seed = seed
	map.captain_count = captain_count
	var blocked: PackedByteArray = HomePlacer.place(map, rng)
	if blocked.is_empty() or not IslandPlacer.place(map, rng, blocked):
		return null
	var first: DistanceField = DistanceField.from(map, map.home_docks[0])
	if not IslandPlacer.remove_without_stop(map, first):
		return null
	var fields: Array[DistanceField] = []
	for dock: Vector2i in map.home_docks:
		fields.append(DistanceField.from(map, dock))
	for dock: Vector2i in map.home_docks:
		if not fields[0].is_reachable(dock):
			return null
	if not SitePlacer.place(map, rng, fields):
		return null
	return map
