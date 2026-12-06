class_name PanelStyle
extends RefCounted
## The look shared by HUD panels: a fairly opaque blue fill and a light 2 px
## border, so they read as UI whatever fog colour is behind them.

const FILL: Color = Color(0.11, 0.2, 0.36, 0.94)
const BORDER: Color = Color(0.82, 0.9, 1.0, 0.95)
const BORDER_WIDTH: int = 2
const CORNER_RADIUS: int = 8
const CONTENT_MARGIN: int = 8
## Gap between a panel and the screen edge.
const SCREEN_MARGIN: float = 16.0


static func make() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = FILL
	style.border_color = BORDER
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(CONTENT_MARGIN)
	return style
