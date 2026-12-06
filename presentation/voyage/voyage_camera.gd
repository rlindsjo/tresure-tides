class_name VoyageCamera
extends Camera2D
## Follows the player's ship; dragging stops that until the next order or
## recentre(). Zoom 0.5 to 2.0; overview(true) fits the whole map.

var runner: VoyageRunner
## Pixels at the top (x) and bottom (y) of the view the overview keeps free, so
## HUD panels do not cover the map's corners (the HUD sets this).
var overview_inset: Vector2 = Vector2.ZERO
var _map_tiles: Vector2i = Vector2i.ONE
var _following: bool = true
var _overview: bool = false
var _saved_zoom: float = 1.0
var _saved_following: bool = true
var _saved_center: Vector2 = Vector2.ZERO
## Camera centre in world pixels (the node position is this, clamped).
var _center: Vector2 = Vector2.ZERO


func setup(new_runner: VoyageRunner) -> void:
	runner = new_runner
	var map: SeaMap = runner.voyage.get_state().map
	_map_tiles = Vector2i(map.width, map.height)
	zoom = Vector2.ONE
	_center = _player_pixels()
	_apply()


func _process(_delta: float) -> void:
	if runner == null:
		return
	if _following and not _overview:
		_center = _player_pixels()
	_apply()


func is_following() -> bool:
	return _following


func is_overview() -> bool:
	return _overview


## Follow the player again (the HUD recentre button, and after each order).
func recentre() -> void:
	if _overview:
		overview(false)
	_following = true
	if runner != null:
		_center = _player_pixels()
		_apply()


func stop_following() -> void:
	_following = false


func overview(on: bool) -> void:
	if on == _overview:
		return
	if on:
		_saved_zoom = zoom.x
		_saved_following = _following
		_overview = true
		_following = false
		_saved_center = _center
		zoom = Vector2.ONE * CameraClamp.overview_zoom(_map_tiles, _view(), overview_inset)
		_center = CameraClamp.overview_center(_map_tiles, zoom.x, overview_inset)
	else:
		_overview = false
		zoom = Vector2.ONE * _saved_zoom
		_following = _saved_following
		_center = _player_pixels() if _following else _saved_center
	_apply()


func toggle_overview() -> void:
	overview(not _overview)


## Drag by a screen-space delta (finger or mouse moved by `delta` pixels).
func pan_by_screen(delta: Vector2) -> void:
	if _overview:
		return
	_following = false
	_center -= delta / zoom.x
	_apply()


## Zoom by `factor` keeping the world point under `screen` fixed.
func zoom_about(factor: float, screen: Vector2) -> void:
	if _overview:
		overview(false)
	var new_zoom: float = CameraClamp.clamp_zoom(zoom.x * factor)
	_center = CameraClamp.center_after_zoom(screen, _center, _view(), zoom.x, new_zoom)
	zoom = Vector2.ONE * new_zoom
	_following = false
	_apply()


func screen_to_world(screen: Vector2) -> Vector2:
	return CameraClamp.screen_to_world(screen, _center, _view(), zoom.x)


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


func _player_pixels() -> Vector2:
	return runner.smoothed_position(runner.player_captain_id) * float(ViewConstants.TILE_PX)


func _apply() -> void:
	if not _overview:  # the overview centre is fixed, and may sit off the clamp
		_center = CameraClamp.clamp_center(_center, _map_tiles, _view(), zoom.x)
	position = _center
