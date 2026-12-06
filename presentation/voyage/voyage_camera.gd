class_name VoyageCamera
extends Camera2D
## Follows the player's selected ship; dragging stops that until the next order or
## recentre(). centre_on() (a minimap tap) moves the view and also stops
## following. Zoom 0.5 to 2.0.

var runner: VoyageRunner
var _map_tiles: Vector2i = Vector2i.ONE
var _following: bool = true
## Camera centre in world pixels (the node position is this, clamped).
var _center: Vector2 = Vector2.ZERO


func setup(new_runner: VoyageRunner) -> void:
	runner = new_runner
	var map: SeaMap = runner.voyage.get_state().map
	_map_tiles = Vector2i(map.width, map.height)
	zoom = Vector2.ONE
	_center = _followed_pixels()
	_apply()


func _process(_delta: float) -> void:
	if runner == null:
		return
	if _following:
		_center = _followed_pixels()
	_apply()


func is_following() -> bool:
	return _following


## Follow the player again (the HUD recentre button, and after each order).
func recentre() -> void:
	_following = true
	if runner != null:
		_center = _followed_pixels()
		_apply()


func stop_following() -> void:
	_following = false


## Centre the view on a map position (fractional tile units), clamped to the map as usual,
## and stop following the ship (the minimap tap).
func centre_on(map_pos_tiles: Vector2) -> void:
	_following = false
	_center = map_pos_tiles * float(ViewConstants.TILE_PX)
	_apply()


## Drag by a screen-space delta (finger or mouse moved by `delta` pixels).
func pan_by_screen(delta: Vector2) -> void:
	_following = false
	_center -= delta / zoom.x
	_apply()


## Zoom by `factor` keeping the world point under `screen` fixed.
func zoom_about(factor: float, screen: Vector2) -> void:
	var new_zoom: float = CameraClamp.clamp_zoom(zoom.x * factor)
	_center = CameraClamp.center_after_zoom(screen, _center, _view(), zoom.x, new_zoom)
	zoom = Vector2.ONE * new_zoom
	_following = false
	_apply()


func screen_to_world(screen: Vector2) -> Vector2:
	return CameraClamp.screen_to_world(screen, _center, _view(), zoom.x)


## Where a world position (tile units) is drawn on screen.
func world_to_screen(tile_pos: Vector2) -> Vector2:
	return _view() * 0.5 + (tile_pos * float(ViewConstants.TILE_PX) - _center) * zoom.x


## The tile under a screen position.
func screen_to_cell(screen: Vector2) -> Vector2i:
	var world: Vector2 = screen_to_world(screen) / float(ViewConstants.TILE_PX)
	return Vector2i(int(floor(world.x)), int(floor(world.y)))


## The visible world rectangle in tile units (for the minimap).
func view_rect_tiles() -> Rect2:
	var size: Vector2 = _view() / zoom.x / float(ViewConstants.TILE_PX)
	return Rect2(_center / float(ViewConstants.TILE_PX) - size * 0.5, size)


func _view() -> Vector2:
	return get_viewport_rect().size


func _followed_pixels() -> Vector2:
	var ship: Ship = runner.selected_ship()
	if ship == null:
		return _center
	return runner.smoothed_position(ship.id) * float(ViewConstants.TILE_PX)


func _apply() -> void:
	_center = CameraClamp.clamp_center(_center, _map_tiles, _view(), zoom.x)
	position = _center
