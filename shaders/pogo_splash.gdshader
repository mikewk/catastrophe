shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool spark_shower = false;
const vec4 WHITE = vec4(1.0, 0.99, 0.91, 1.0);
const vec4 GOLD = vec4(1.0, 0.81, 0.33, 1.0);
const vec4 AMBER = vec4(0.96, 0.55, 0.14, 1.0);

void fragment() {
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5 - 0.5 / TEXTURE_PIXEL_SIZE;
	COLOR = vec4(0.0);
	if (spark_shower) {
		// Alternate high and low four-point stars in a widening fan.
		for (int i = -5; i <= 5; i++) {
			float lane = float(i);
			float high = mod(abs(lane), 2.0);
			float lift = 48.0 - 4.0 * abs(lane) + 22.0 * high;
			vec2 pos = vec2(lane * (2.8 + 7.0 * progress),
					progress * (32.0 * progress - lift));
			vec2 d = abs(p - pos);
			d.y /= 1.4;
			float size = (4.0 + 3.0 * high) * (1.0 - progress);
			float star = max(d.x, d.y) + 3.0 * min(d.x, d.y);
			if (star < size + 0.5) {
				COLOR = star < size * 0.68 ? WHITE : GOLD;
			}
		}
	} else {
		// Two expanding ellipses. Break the rims into arcs as they fade.
		vec2 q = vec2(p.x, p.y / 0.45);
		float radius = length(q);
		for (int i = 0; i < 2; i++) {
			float t = progress * 1.2 - 0.2 * float(i);
			if (t < 0.0 || t >= 1.0) { continue; }
			float edge = 6.0 + 43.0 * t * (2.0 - t);
			float depth = edge - radius;
			if (depth >= 0.0 && depth < 4.0 * (1.0 - t)) {
				if (t < 0.45 || sin(9.0 * atan(q.y, q.x)) > (t - 0.65) * 3.0) {
					COLOR = depth < 0.8 ? AMBER : (depth < 2.0 ? WHITE : GOLD);
				}
			}
			if (abs(p.y) < 2.0 * (1.0 - t) && abs(abs(p.x) - edge) < 9.0 * (1.0 - t)) {
				COLOR = WHITE;
			}
		}
	}
	if (progress < 0.2 && length(p) < 9.0 - 30.0 * progress) {
		COLOR = length(p) < 6.0 - 25.0 * progress ? WHITE : GOLD;
	}
}
