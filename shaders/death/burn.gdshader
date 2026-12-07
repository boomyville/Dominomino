shader_type canvas_item;
// Death: burns away in a noisy pattern, with a glowing edge where it burns.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 edge_color : source_color = vec3(1.0, 0.45, 0.1);
uniform float edge_width = 0.1;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float n = 0.75 * value_noise(cell * 0.15) + 0.25 * hash(floor(cell / 2.0));
	// d > edge_width: not burning yet, 0 to edge_width: burning, below 0: gone
	float d = n - mix(-edge_width, 1.0, progress);
	float e = 1.0 - clamp(d / edge_width, 0.0, 1.0);
	COLOR = vec4(mix(src.rgb, edge_color, e), src.a * step(0.0, d));
}
