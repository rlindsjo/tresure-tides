class_name HarbourButton
extends RefCounted
## The harbour screen's buttons: the HUD look, at least a finger high, long
## texts wrapped, and clearly greyed when disabled. Only the harbour uses the
## disabled look; PanelStyle (and so the HUD) is unchanged.

## Smallest touch target height on the harbour screen.
const MIN_HEIGHT: float = 48.0
const DISABLED_FILL: Color = Color(0.27, 0.29, 0.32, 0.95)
const DISABLED_BORDER: Color = Color(0.45, 0.46, 0.49, 0.95)
const DISABLED_TEXT: Color = Color(0.62, 0.63, 0.66)


static func make(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = MIN_HEIGHT
	PanelStyle.style_button(button)
	var disabled: StyleBoxFlat = PanelStyle.make()
	disabled.bg_color = DISABLED_FILL
	disabled.border_color = DISABLED_BORDER
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_disabled_color", DISABLED_TEXT)
	return button
