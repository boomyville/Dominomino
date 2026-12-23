shader_type canvas_item;
// A line round a convex or concave polygon, with an optional pulsing glow outside it (domino_outline.gd).

uniform vec2 points[6];
uniform int count = 4;
uniform vec4 line_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float width = 4.0;
uniform float glow = 0.0;
uniform bool hollow = false;      // nothing inside the shape (no picture covers it)

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// distance to the polygon, negative inside
float polygon(vec2 p) {
	float d = dot(p - points[0], p - points[0]);
	float s = 1.0;
	int j = count - 1;
	for (int i = 0; i < count; i++) {
		vec2 e = points[j] - points[i];
		vec2 w = p - points[i];
		vec2 b = w - e * clamp(dot(w, e) / max(dot(e, e), 0.0001), 0.0, 1.0);
		d = min(d, dot(b, b));
		bvec3 c = bvec3(p.y >= points[i].y, p.y < points[j].y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) {
			s = -s;
		}
		j = i;
	}
	return s * sqrt(d);
}

void fragment() {
	float d = polygon(pos);
	float a = step(d, width);
	if (glow > 0.0) {
		float pulse = 0.5 + 0.5 * sin(TIME * 4.0);
		float halo = clamp(1.0 - (d - width) / glow, 0.0, 1.0);
		a = max(a, halo * halo * (0.25 + 0.75 * pulse));
	}
	if (hollow) {
		a *= step(0.0, d);
	}
	COLOR = vec4(line_color.rgb, line_color.a * a);
}
