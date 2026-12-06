class_name Minimap
extends Control
## Corner minimap: revealed terrain, fog elsewhere, claim owners, the player's
## known treasure X (through fog), the player's ships (the selected one larger), rivals within sight, and
## the camera's view rectangle. A tap or drag moves the camera there (it stops
## following the ship; changed after Playtest 1). Input is consumed here so
## it never reaches the map as an order.

const WIDTH: float = 220.0
## Panel-coloured frame between the border line and the map.
const FRAME: float = 5.0
const SEA: Color = Color("2a6fa8")
const SAND: Color = Color("e0cf8a")
const GRASS: Color = Color("5a9a45")
const ROCK: Color = Color("77777a")
const BORDER: Color = PanelStyle.BORDER
const VIEW_OUTLINE: Color = Color(1, 1, 1, 0.95)
## Radius of the selected ship's marker (own other ships are 7, rivals 6).
const SELECTED_RADIUS: float = 10.0
const TREASURE: Color = Color("ff3b30")

var runner: VoyageRunner
var camera: VoyageCamera
var _map_tiles: Vector2i = Vector2i.ONE
var _rect: Rect2
var _terrain: ImageTexture
var _fog: FogImage
var _items: Array[Dictionary] = []
var _mouse_down: bool = false  # a left press landed here and is still held
var _touch_index: int = -1  # the finger being followed, or -1


func setup(new_runner: VoyageRunner, new_camera: VoyageCamera) -> void:
	runner = new_runner
	camera = new_camera
	var map: SeaMap = runner.voyage.get_state().map
	_map_tiles = Vector2i(map.width, map.height)
	var aspect: float = float(map.height) / float(map.width)
	custom_minimum_size = Vector2(WIDTH, roundf((WIDTH - 2.0 * FRAME) * aspect) + 2.0 * FRAME)
	size = custom_minimum_size
	var inner: Rect2 = MinimapGeometry.map_rect(_map_tiles, size - Vector2.ONE * 2.0 * FRAME)
	_rect = Rect2(inner.position + Vector2.ONE * FRAME, inner.size)
	_terrain = ImageTexture.create_from_image(_terrain_image(map))
	_fog = FogImage.new(map.width, map.height, 0, FogStyle.color_of(FogStyle.current))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	runner.ticked.connect(_on_ticked)
	_refresh()


func _process(_delta: float) -> void:
	if runner != null:
		queue_redraw()  # the camera view rectangle moves every frame


func _on_ticked(_events: Array[GameEvent]) -> void:
	_refresh()


func _refresh() -> void:
	var state: VoyageState = runner.voyage.get_state()
	var player: Captain = state.get_captain(runner.player_captain_id)
	if player == null:
		return
	_fog.refresh(player.fog)
	_items = LootVisibility.items_for(state, player.id)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var at: Variant = _view_point(event)
	if at != null and camera != null:
		camera.centre_on(MinimapGeometry.point_to_tile(at, _map_tiles, _rect))
	if event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event is InputEventMouseMotion:
		accept_event()


## The local point a tap or drag event asks the camera to move to, or null.
## A drag only counts when its press landed on the minimap (a mouse drag that
## started on the map and crosses the minimap does not), with several fingers
## only the first touch that pressed here is followed, and mouse events
## emulated from touch are ignored (the touch itself is handled).
func _view_point(event: InputEvent) -> Variant:
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.button_index != MOUSE_BUTTON_LEFT or b.device == InputEvent.DEVICE_ID_EMULATION:
			return null
		_mouse_down = b.pressed
		return b.position if b.pressed else null
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		if m.device == InputEvent.DEVICE_ID_EMULATION:
			return null
		if (m.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_mouse_down = false  # the release was lost
		elif _mouse_down:
			return m.position
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and (_touch_index < 0 or t.index == _touch_index):
			_touch_index = t.index
			return t.position
		if not t.pressed and t.index == _touch_index:
			_touch_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_index:
			return d.position
	return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_index = -1
		_mouse_down = false


func _draw() -> void:
	if runner == null or _terrain == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), PanelStyle.FILL)
	draw_texture_rect(_terrain, _rect, false)
	if _fog.texture != null:
		draw_texture_rect(_fog.texture, _rect, false)
	var state: VoyageState = runner.voyage.get_state()
	for item: Dictionary in _items:
		_draw_item(item)
	_draw_ships(state)
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 2.0)
	draw_rect(MinimapGeometry.view_rect(camera.view_rect_tiles(), _map_tiles, _rect),
			VIEW_OUTLINE, false, 2.0)


func _draw_item(item: Dictionary) -> void:
	var at: Vector2 = _point(Vector2(item["cell"]) + Vector2(0.5, 0.5))
	match item["kind"]:
		LootVisibility.CLAIM:
			var slot: int = int(item["owner_slot"])
			var color: Color = ViewConstants.slot_color(slot) if slot >= 0 else Color.WHITE
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), color)
		LootVisibility.TREASURE:
			draw_line(at - Vector2(4, 4), at + Vector2(4, 4), TREASURE, 2.0)
			draw_line(at - Vector2(4, -4), at + Vector2(4, -4), TREASURE, 2.0)


## Ships drawn: the player's and rivals within its vision.
func shown_ships() -> Array[Ship]:
	return Visibility.visible_ships(runner.voyage.get_state(), runner.player_captain_id)


## Loot items drawn (claims, treasure X ...), as LootVisibility gives them.
func shown_items() -> Array[Dictionary]:
	return _items


## The fog image (alpha 255 where unexplored), drawn over the terrain.
func fog_image() -> Image:
	return _fog.image


func _draw_ships(state: VoyageState) -> void:
	for ship: Ship in shown_ships():
		var captain: Captain = state.get_captain(ship.captain_id)
		var color: Color = ViewConstants.slot_color(captain.slot if captain != null else 0)
		var at: Vector2 = _point(runner.smoothed_position(ship.id))
		var is_player: bool = ship.captain_id == runner.player_captain_id
		var selected: bool = ship.id == runner.selection.selected_id
		if selected:
			draw_circle(at, SELECTED_RADIUS + 2.0, Color.BLACK)
		var outer: float = SELECTED_RADIUS if selected else (7.0 if is_player else 6.0)
		draw_circle(at, outer, Color.WHITE)
		draw_circle(at, outer - 2.5, color)


func _point(tile: Vector2) -> Vector2:
	return MinimapGeometry.tile_to_point(tile, _map_tiles, _rect)


static func _terrain_image(map: SeaMap) -> Image:
	var img: Image = Image.create(map.width, map.height, false, Image.FORMAT_RGBA8)
	for y: int in map.height:
		for x: int in map.width:
			img.set_pixel(x, y, _color_of(map.get_kind(Vector2i(x, y))))
	return img


static func _color_of(kind: int) -> Color:
	match kind:
		TileKind.Kind.SAND:
			return SAND
		TileKind.Kind.GRASS:
			return GRASS
		TileKind.Kind.ROCK:
			return ROCK
	return SEA
