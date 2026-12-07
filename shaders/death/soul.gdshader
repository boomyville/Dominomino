shader_type canvas_item;
// Death: turns pale and ghostly, wobbles and floats up, fading as it goes.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 body = vec4(0.0, 0.0, 1.0, 1.0);     // where the sprite is in the texture (uv: left, top, right, bottom)
uniform vec3 soul_color : source_color = vec3(0.75, 0.9, 1.0);
uniform float rise = 0.3;                         // how far it floats up (uv)

void fragment() {
	float wobble = sin(UV.y * 40.0 + progress * 12.0) * 0.012 * progress;
	vec2 uv = vec2(UV.x + wobble, UV.y + rise * progress);
	vec4 src = texture(TEXTURE, uv);
	vec3 col = mix(src.rgb, soul_color, smoothstep(0.0, 0.4, progress)) + vec3(0.25 * progress);
	float height = max(body.w - body.y, 0.0001);
	float y = clamp((UV.y - body.y) / height, 0.0, 1.0);      // 0 at the head, 1 at the feet
	float a = src.a * (1.0 - progress) * mix(1.0, 0.5 + 0.5 * y, progress);
	COLOR = vec4(col, a);
}
