class_name LootVisibility
extends RefCounted
## Pure rule: which loot items the viewer sees, from the state alone.
##
## Items are dictionaries {kind, id, cell, owner_slot}, sorted by kind order
## (crate, wreck, claim, home_dock, treasure) then id. `owner_slot` is the slot
## of the owning captain (claims and home docks) or -1.
## Everything needs a revealed cell (a claim: its dock or any island tile), except the viewer's known undug treasure,
## which shows through fog (a map piece is for that).

const CRATE: String = "crate"
const WRECK: String = "wreck"
const CLAIM: String = "claim"
const HOME_DOCK: String = "home_dock"
const TREASURE: String = "treasure"
const KIND_ORDER: Array[String] = [CRATE, WRECK, CLAIM, HOME_DOCK, TREASURE]


## Stable key of an item, for diffing between ticks.
static func key_of(item: Dictionary) -> String:
	return "%s:%d" % [item["kind"], item["id"]]


static func items_for(state: VoyageState, viewer_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var viewer: Captain = state.get_captain(viewer_id)
	if viewer == null:
		return out
	for crate: Crate in state.crates:
		if crate.is_present() and Visibility.is_revealed(state, viewer_id, crate.tile):
			out.append(_item(CRATE, crate.id, crate.tile))
	for wreck: Wreck in state.wrecks:
		if not wreck.is_empty() and Visibility.is_revealed(state, viewer_id, wreck.tile):
			out.append(_item(WRECK, wreck.id, wreck.tile))
	for claim: IslandClaim in state.claims:
		var island: IslandSite = state.map.get_island(claim.island_id)
		if island != null and _island_revealed(state, viewer_id, island):
			out.append(_item(CLAIM, claim.island_id, _flag_cell(island), _slot_of(state, claim.owner)))
	for captain: Captain in state.captains:
		if Visibility.is_revealed(state, viewer_id, captain.home_dock):
			out.append(_item(HOME_DOCK, captain.id, captain.home_dock, captain.slot))
	for spot: TreasureSpot in state.treasure:
		if not spot.dug and viewer.known_treasure.has(spot.id):
			out.append(_item(TREASURE, spot.id, spot.tile))
	out.sort_custom(_before)
	return out


## Revealed if the dock or any island tile is.
static func _island_revealed(state: VoyageState, viewer_id: int, island: IslandSite) -> bool:
	if Visibility.is_revealed(state, viewer_id, island.dock):
		return true
	for tile: Vector2i in island.tiles:
		if Visibility.is_revealed(state, viewer_id, tile):
			return true
	return false


## The flag stands on the island tile nearest the dock (ties: lower y, then x).
static func _flag_cell(island: IslandSite) -> Vector2i:
	var best: Vector2i = island.dock
	var best_d: int = 1 << 30
	for tile: Vector2i in island.tiles:
		var d: int = (tile - island.dock).length_squared()
		if d < best_d or (d == best_d and (tile.y < best.y or (tile.y == best.y and tile.x < best.x))):
			best = tile
			best_d = d
	return best


static func _item(kind: String, id: int, cell: Vector2i, owner_slot: int = -1) -> Dictionary:
	return {"kind": kind, "id": id, "cell": cell, "owner_slot": owner_slot}


static func _slot_of(state: VoyageState, captain_id: int) -> int:
	var captain: Captain = state.get_captain(captain_id)
	return captain.slot if captain != null else -1


static func _before(a: Dictionary, b: Dictionary) -> bool:
	var ka: int = KIND_ORDER.find(a["kind"])
	var kb: int = KIND_ORDER.find(b["kind"])
	if ka != kb:
		return ka < kb
	return int(a["id"]) < int(b["id"])
