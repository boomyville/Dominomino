shader_type canvas_item;
// Death: the enemy fades out.

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	COLOR = vec4(src.rgb, src.a * (1.0 - progress));
}
