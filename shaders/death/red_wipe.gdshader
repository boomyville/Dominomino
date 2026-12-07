shader_type canvas_item;
// Death: flashes pure red, then fades away from the feet up to the head.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 body = vec4(0.0, 0.0, 1.0, 1.0);     // where the sprite is in the texture (uv: left, top, right, bottom)
uniform vec3 flash_color : source_color = vec3(1.0, 0.05, 0.05);

const float FLASH_END = 0.4;      // the first part of the death is the flashing

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float height = max(body.w - body.y, 0.0001);
	float y = clamp((UV.y - body.y) / height, 0.0, 1.0);      // 0 at the head, 1 at the feet

	float red = 1.0;
	float keep = 1.0;
	if (progress < FLASH_END) {
		// four blinks: normal, red, normal, red ... and it ends on red
		red = step(0.5, fract(progress / FLASH_END * 4.0));
	} else {
		float q = (progress - FLASH_END) / (1.0 - FLASH_END);      // 0..1 through the fade
		// the front of the fade climbs from the feet (y = 1) to the head (y = 0), 0.3 of the height thick
		float k = (y - (1.0 - q * 1.3)) / 0.3;
		keep = 1.0 - clamp(k, 0.0, 1.0);
	}
	COLOR = vec4(mix(src.rgb, flash_color, red), src.a * keep);
}
