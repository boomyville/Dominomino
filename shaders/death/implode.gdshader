shader_type canvas_item;
// Death: flashes white, squashes flat into a line, and the line shrinks to nothing.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 body = vec4(0.0, 0.0, 1.0, 1.0);     // where the sprite is in the texture (uv: left, top, right, bottom)

void fragment() {
	vec2 pivot = vec2((body.x + body.z) * 0.5, (body.y + body.w) * 0.5);
	float sy = mix(1.0, 0.02, smoothstep(0.0, 0.5, progress));
	float sx = 1.0 - smoothstep(0.5, 1.0, progress);
	vec2 uv = pivot + (UV - pivot) / vec2(max(sx, 0.001), sy);
	vec4 src = texture(TEXTURE, uv);
	vec3 col = mix(src.rgb, vec3(1.0), 0.9 * smoothstep(0.0, 0.5, progress));
	COLOR = vec4(col, src.a * step(0.002, sx));
}
