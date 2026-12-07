shader_type canvas_item;
// Death: the sprite turns into one solid color, then is blown away like a plume of dust.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 body = vec4(0.0, 0.0, 1.0, 1.0);     // where the sprite is in the texture (uv: left, top, right, bottom)
uniform vec2 wind = vec2(-1.0, -0.5);             // which way the dust goes (in the texture, set by the game)
uniform vec3 dust_color : source_color = vec3(0.86, 0.82, 0.74);
uniform float reach = 0.4;                        // how far the dust flies (uv)

const float SOLID_END = 0.2;      // the first part of the death is the change to one color
const int STEPS = 12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// When (0..1 through the blowing) the chunk of sprite at uv comes off: the downwind side first, a little random.
float detach_time(vec2 uv, vec2 px) {
	vec2 cell = floor(uv / (px * 2.0));
	vec2 b = (uv - body.xy) / max(body.zw - body.xy, vec2(0.0001));
	float along = clamp(dot(b - 0.5, normalize(wind)) + 0.5, 0.0, 1.0);
	return 0.6 * hash(cell) + 0.4 * (1.0 - along);
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float solid = clamp(progress / SOLID_END, 0.0, 1.0);
	vec3 col = mix(src.rgb, dust_color, solid);
	float alpha = src.a;

	if (progress > SOLID_END) {
		float q = clamp((progress - SOLID_END) / (1.0 - SOLID_END), 0.0, 1.0);
		// what has not come off yet stays where it is
		alpha = src.a * step(q, detach_time(UV, px));
		// what has come off flew from somewhere upwind: look back along the wind for the chunk that is here now
		float dust = 0.0;
		for (int i = 1; i < STEPS; i++) {
			float s = float(i) / float(STEPS - 1);
			vec2 origin = UV - normalize(wind) * s * reach;
			float t = detach_time(origin, px);
			float travel = clamp((q - t) * 2.0, 0.0, 1.0);
			float here = step(t, q) * step(abs(s - travel), 0.6 / float(STEPS - 1));
			dust = max(dust, texture(TEXTURE, origin).a * here * (1.0 - travel));
		}
		alpha = max(alpha, dust);
		alpha *= 1.0 - smoothstep(0.85, 1.0, progress);
		col = dust_color * (0.82 + 0.18 * hash(floor(UV / (px * 2.0)) + 7.0));
	}
	COLOR = vec4(col, alpha);
}
