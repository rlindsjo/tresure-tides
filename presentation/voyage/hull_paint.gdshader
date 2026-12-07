shader_type canvas_item;
// Glossy paint over a hull: the mask holds the blobs, `threshold` dissolves
// them in patches (noise below the threshold stays) as coverage falls.
uniform sampler2D paint_mask : filter_linear;
uniform float threshold : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 hull = texture(TEXTURE, UV);
	vec4 paint = texture(paint_mask, UV);
	float n = value_noise(UV * 14.0);
	float keep = step(n, threshold) * paint.a * hull.a;
	float gloss = smoothstep(0.55, 0.9, value_noise(UV * 30.0 + 3.0)) * 0.25;
	COLOR = vec4(paint.rgb + vec3(gloss), keep);
}
