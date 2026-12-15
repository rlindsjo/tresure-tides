shader_type canvas_item;
// Recolours the sail of the red Kenney ship: pixels that are clearly red with
// grey-ish green and blue (the hull is brown, the cross white) take `sail`,
// keeping the original shading.
uniform vec4 sail : source_color = vec4(0.2, 0.4, 0.9, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	// Ratios keep the darker, shaded parts of the sail; the brown hull has g > 0.5 r.
	bool is_sail = c.a > 0.5 && c.r > 0.25 && c.r > 2.0 * c.g && c.r > 2.0 * c.b;
	if (is_sail) {
		float shade = c.r / 0.85;
		c.rgb = clamp(sail.rgb * shade, 0.0, 1.0);
	}
	COLOR = c;
}
