shader_type canvas_item;
// Rounds the blocky fog mask (1 px per tile). Blurs the mask with a few
// linearly filtered taps, then thresholds the alpha with a narrow smoothstep:
// lone tiles stop poking out as spikes, the outline becomes a smooth contour,
// and fully fogged areas stay opaque.
// Accepted trade-off: the threshold may partly fog the 4 axis-tip tiles of a
// reveal circle and may show one-tile notches between revealed areas. Rival
// ships are hidden by Visibility and loot by LootVisibility, not by the fog.

uniform float blur_radius : hint_range(0.0, 2.0) = 0.9;   // in tiles (texels)
uniform float edge_low : hint_range(0.0, 1.0) = 0.40;     // blurred alpha where fog starts
uniform float edge_high : hint_range(0.0, 1.0) = 0.60;    // blurred alpha where fog is opaque

varying vec4 tint;  // vertex colour incl. modulate (COLOR in fragment() also has the texture)

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_radius;
	float a = texture(TEXTURE, UV).a * 4.0;
	a += texture(TEXTURE, UV + vec2(px.x, px.y)).a;
	a += texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
	a += texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
	a += texture(TEXTURE, UV + vec2(-px.x, -px.y)).a;
	a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a * 2.0;
	a += texture(TEXTURE, UV + vec2(-px.x, 0.0)).a * 2.0;
	a += texture(TEXTURE, UV + vec2(0.0, px.y)).a * 2.0;
	a += texture(TEXTURE, UV + vec2(0.0, -px.y)).a * 2.0;
	a /= 16.0;
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(edge_low, edge_high, a)) * tint;
}
