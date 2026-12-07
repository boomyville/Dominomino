shader_type canvas_item;
// Death: the sprite breaks up into bigger and bigger blocks, and the blocks vanish one by one.

uniform float progress : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float size = floor(mix(1.0, 24.0, progress * progress));
	vec2 cell = floor(UV / (px * size));
	vec4 src = texture(TEXTURE, (cell + 0.5) * px * size);
	float keep = step(smoothstep(0.3, 1.0, progress), hash(cell + 3.0));
	COLOR = vec4(src.rgb, src.a * keep);
}
