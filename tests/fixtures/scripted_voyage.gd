class_name ScriptedVoyage
extends RefCounted
## A scripted 4-captain voyage on ValidMapBuilder's map, shared by the
## determinism test and tools/record_replay.gd. Every captain runs the same
## plan mirrored into its own quadrant (slot order = ValidMapBuilder's): crates,
## a wreck, banking at home, harbour island claims, a re-order, a cancel, and a
## late rival claim. Captains 1 and 2 hold map pieces, so captain 1 digs
## treasure. At the end captains 1 and 4 (both sloops) fight over the same crate
## point and the same island, so the lower-id-first tie rules are exercised:
## both wait on the crate tile and take it on the tick it respawns, then both
## start a claim on the same tick and finish it on the same tick.

const SIM_SEED: int = 4242
const DURATION_SECONDS: float = 200.0
const SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.BRIGANTINE,
	ShipClass.Kind.GALLEON, ShipClass.Kind.SLOOP]


const CONTESTED_CRATE: Vector2i = Vector2i(12, 18)
## Island 3 is captain 2's harbour island (its dock is mirrored into quadrant 1).
const CONTESTED_ISLAND: int = 3
const CONTESTED_ISLAND_DOCK: Vector2i = Vector2i(54, 5)


static func commands() -> Array[Command]:
	var out: Array[Command] = []
	for q: int in 4:
		var id: int = q + 1
		var home: Vector2i = _mirror(Vector2i(1, 1), q)
		out.append(_sail(id, 0, _mirror(Vector2i(4, 8), q)))      # crate
		# Re-order before arriving at the first crate? Slot 3 changes its mind.
		if q == 3:
			out.append(_sail(id, 10, _mirror(Vector2i(6, 10), q)))
		out.append(_sail(id, 120, _mirror(Vector2i(6, 10), q)))   # wreck, then salvage
		out.append(_sail(id, 300, home))                          # bank
		out.append(_sail(id, 500, _mirror(Vector2i(16, 2), q)))   # crate
		out.append(_claim(id, 650, q * 3))                        # own harbour island
		out.append(_sail(id, 900, _mirror(Vector2i(12, 18), q)))  # crate far away
		if q == 2:
			out.append(_cancel(id, 940))                          # stop mid-sea
			out.append(_sail(id, 1000, _mirror(Vector2i(28, 16), q)))
		out.append(_claim(id, 1100, q * 3 + 1))                   # second island
		if q == 0:
			out.append(_sail(id, 1500, _mirror(Vector2i(29, 3), q)))  # treasure, then dig
		out.append(_sail(id, 1800, home))                         # bank again
	# Contention: both sloops park on one crate point (collected, then contested
	# when it respawns), then both claim captain 2's island together.
	for id: int in [1, 4]:
		out.append(_sail(id, 2200, CONTESTED_CRATE))
		out.append(_sail(id, 2950, CONTESTED_ISLAND_DOCK))
		out.append(_claim(id, 3350, CONTESTED_ISLAND))
		out.append(_sail(id, 3600, _mirror(Vector2i(1, 1), 0 if id == 1 else 3)))
	# Rival raids: captain 2 takes captain 1's island late, captain 1 retakes it.
	out.append(_claim(2, 1500, 0))
	out.append(_claim(1, 2100, 0))
	return out


static func _mirror(c: Vector2i, quadrant: int) -> Vector2i:
	var x: int = c.x
	var y: int = c.y
	if quadrant == 1 or quadrant == 2:
		x = ValidMapBuilder.WIDTH - 1 - x
	if quadrant == 2 or quadrant == 3:
		y = ValidMapBuilder.HEIGHT - 1 - y
	return Vector2i(x, y)


static func _sail(captain_id: int, tick: int, target: Vector2i) -> Command:
	var c := SailToCommand.new()
	c.captain_id = captain_id
	c.tick = tick
	c.target = target
	return c


static func _claim(captain_id: int, tick: int, island_id: int) -> Command:
	var c := ClaimCommand.new()
	c.captain_id = captain_id
	c.tick = tick
	c.island_id = island_id
	return c


static func _cancel(captain_id: int, tick: int) -> Command:
	var c := CancelCommand.new()
	c.captain_id = captain_id
	c.tick = tick
	return c
