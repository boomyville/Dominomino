shader_type canvas_item;
// Death: slices of the sprite slide sideways, the colors split apart, and the slices flicker out.

uniform float progress : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float band = floor(UV.y / (px.y * 3.0));
	float tick = floor(progress * 16.0);
	float amount = clamp(progress * 2.0, 0.0, 1.0);
	float shift = (hash(vec2(band, tick)) - 0.5) * 0.35 * amount;
	float split = 0.03 * amount;
	vec4 r = texture(TEXTURE, UV + vec2(shift + split, 0.0));
	vec4 g = texture(TEXTURE, UV + vec2(shift, 0.0));
	vec4 b = texture(TEXTURE, UV + vec2(shift - split, 0.0));
	float a = max(r.a, max(g.a, b.a));
	float flicker = step(0.35, hash(vec2(band + 17.0, tick)));
	float gone = step(hash(vec2(band, 99.0)), progress * progress * 1.2);
	a *= mix(1.0, flicker, progress) * (1.0 - gone);
	COLOR = vec4(r.r, g.g, b.b, a);
}
