shader_type canvas_item;
render_mode unshaded;
// Pounce landing: a flat dome of cyan energy spreading along the ground,
// a flash along the floor line and sparks hopping outward. Drawn by
// ShaderBurst on a blank quad whose floor line is `ground_y` pixels below
// its centre; nothing is drawn below the floor.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 energy_color : source_color = vec4(0.498, 0.847, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.239, 0.608, 0.914, 0.75);
uniform float ground_y = 6.0;
// Widest the wave spreads either side, in pixels.
uniform float reach = 30.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	p.y -= ground_y; // floor line at y = 0, up is negative
	float ease = 1.0 - pow(1.0 - progress, 3.0);
	float life = 1.0 - smoothstep(0.35, 1.0, progress);
	float noise = hash(px + floor(progress * 16.0) * 4.3);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;
	int level = 0; // 0 none, 1 glow, 2 energy, 3 core

	if (p.y <= 0.5) {
		// Dome: the top half of a flat ellipse.
		float rx = mix(4.0, reach, ease);
		float e = length(vec2(p.x / rx, p.y / (rx * 0.3)));
		float edge = abs(e - 1.0) * rx * 0.3;
		if (edge < 0.7 && noise < life * 1.4) {
			level = progress < 0.3 ? 2 : 1;
		} else if (e < 1.0 && checker && noise < life * 0.6) {
			level = 1;
		}

		// Flash along the floor line.
		if (abs(p.y) < 0.6 && abs(p.x) < rx && noise < life * 1.2) {
			level = max(level, progress < 0.2 ? 3 : 2);
		}

		// Sparks hopping outward in little arcs.
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float side = mod(fi, 2.0) < 1.0 ? -1.0 : 1.0;
			float dist = mix(8.0, reach, hash(vec2(fi, seed)));
			float hop = mix(4.0, 9.0, hash(vec2(seed, fi)));
			vec2 s = vec2(side * dist * ease, -hop * 4.0 * ease * (1.0 - ease));
			vec2 q = abs(p - floor(s) - 0.5);
			if (max(q.x, q.y) < 0.6 && noise < life * 1.5) {
				level = max(level, 2);
			}
		}
	}

	if (level == 3) {
		COLOR = core_color;
	} else if (level == 2) {
		COLOR = energy_color;
	} else if (level == 1) {
		COLOR = glow_color;
	} else {
		COLOR = vec4(0.0);
	}
}
