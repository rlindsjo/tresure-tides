class_name MapGenerator
extends RefCounted
## Builds a valid SeaMap from a seed and a captain count (3 or 4).
##
## Each candidate is built from its own seed (the original for the first, then
## seeds derived from it and the attempt number), so the result depends only on
## the arguments. Candidates are checked with MapValidator; the first valid one
## wins. Order of work per candidate: home docks and islets, islands, distance
## fields, then sites (SitePlacer) balanced for fairness.

const MAX_ATTEMPTS: int = 200


## The map only. Null for an unsupported captain count.
static func generate(seed: int, captain_count: int) -> SeaMap:
	return generate_with_report(seed, captain_count).map


## The map and the number of candidates tried. For an unsupported captain count
## the map is null and attempts 0. If MAX_ATTEMPTS candidates all fail (not
## expected), reports an error and returns the last candidate, which is invalid.
static func generate_with_report(seed: int, captain_count: int) -> GeneratedMap:
	var report := GeneratedMap.new()
	if SeaMap.size_for(captain_count) == Vector2i.ZERO:
		return report
	for attempt: int in range(1, MAX_ATTEMPTS + 1):
		report.attempts = attempt
		report.map = _candidate(seed, captain_count, _attempt_seed(seed, attempt))
		if report.map != null and MapValidator.validate(report.map).valid:
			return report
	push_error("MapGenerator: no valid map for seed %d after %d attempts" % [seed, MAX_ATTEMPTS])
	return report


## Attempt 1 uses the seed itself; later ones mix in the attempt number
## (64-bit wrapping arithmetic, identical on every run).
static func _attempt_seed(seed: int, attempt: int) -> int:
	if attempt == 1:
		return seed
	return seed * 6364136223846793005 + attempt * 1442695040888963407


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
	var fields: Array[DistanceField] = []
	for dock: Vector2i in map.home_docks:
		fields.append(DistanceField.from(map, dock))
	for dock: Vector2i in map.home_docks:
		if not fields[0].is_reachable(dock):
			return null
	if not SitePlacer.place(map, rng, fields):
		return null
	return map
