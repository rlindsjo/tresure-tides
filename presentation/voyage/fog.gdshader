shader_type canvas_item;
// Rounds the blocky fog mask (1 px per tile). Blurs the mask with a few
// linearly filtered taps, then thresholds the alpha with a narrow smoothstep:
// lone tiles stop poking out as spikes, the outline becomes a smooth contour,
// and fully fogged areas stay opaque.
// Accepted trade-off: the threshold may partly soften the corners of the vision
// octagon and may show one-tile notches between revealed areas. Rival
// ships are hidden by Visibility and loot by LootVisibility, not by the fog.

uniform float blur_radius : hint_range(0.0, 2.0) = 0.9;   // in tiles (texels)
uniform float edge_low : hint_range(0.0, 1.0) = 0.40;     // blurred alpha where fog starts
uniform float edge_high : hint_range(0.0, 1.0) = 0.60;    // blurred alpha where fog is opaque

uniform vec3 fog_color : source_color = vec3(0.56, 0.64, 0.70);
uniform float noise_amount : hint_range(0.0, 0.2) = 0.04;  // subtle mist grain

varying vec4 tint;  // vertex colour incl. modulate (COLOR in fragment() also has the texture)

float hash21(vec2 p) {
	// Sin-free hash (keeps precision on mobile and web GPUs).
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Bilinear value noise with smoothstep weights: no visible grid.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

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
	// Smooth two-octave value noise fixed to the map: features of a few tiles.
	vec2 g = UV / TEXTURE_PIXEL_SIZE;
	float n = value_noise(g / 3.0) * 0.65 + value_noise(g / 1.4 + 17.0) * 0.35;
	vec3 rgb = fog_color * (1.0 + (n - 0.5) * 2.0 * noise_amount);
	COLOR = vec4(rgb, smoothstep(edge_low, edge_high, a)) * tint;
}
