shader_type canvas_item;
render_mode unshaded;
// Dash attack special, held for the whole lunge: a bow of cyan energy
// splitting the air in front of the cat and speed streaks streaming off
// behind it. Drawn by ShaderBurst on a blank quad centred on the cat's body,
// +x pointing the way the cat lunges.

uniform float elapsed = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 energy_color : source_color = vec4(0.498, 0.847, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.239, 0.608, 0.914, 0.75);
// Centre of the bow's curve, in pixels from the middle of the quad.
uniform vec2 bow_center = vec2(-10.0, 0.0);
uniform float bow_radius = 24.0;
// Half the angle the bow covers, in degrees.
uniform float bow_half_span = 55.0;
uniform float streak_speed = 360.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	float appear = min(elapsed * 25.0, 1.0);
	float noise = hash(px + floor(elapsed * 30.0) * 2.9);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;
	int level = 0; // 0 none, 1 glow, 2 energy, 3 core

	// The bow: two arcs, the outer one thick and bright, tapering at the tips.
	vec2 d = p - bow_center;
	float r = length(d);
	float ang = atan(d.y, d.x);
	float span = radians(bow_half_span);
	if (abs(ang) < span) {
		float env = cos(ang / span * 1.5708);
		float flick = 0.4 * step(0.5, fract(elapsed * 15.0));
		float w = (2.6 + flick) * pow(env, 0.7);
		float outer = abs(r - bow_radius);
		float inner = abs(r - (bow_radius - 5.0));
		if (outer < w * 0.5) {
			level = 3;
		} else if (outer < w || inner < w * 0.35) {
			level = 2;
		} else if (outer < w + 1.2 || (inner < w * 0.35 + 1.0 && checker)) {
			level = 1;
		}
	}

	// Speed streaks: rows scrolling backward, brightest at their front end,
	// thinning out towards the back of the quad.
	float back = smoothstep(-size.x * 0.5, -10.0, p.x);
	if (p.x < 8.0) {
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float y = -11.0 + fi * 4.2 + (hash(vec2(fi, 5.0)) - 0.5) * 1.5;
			if (abs(p.y - y) > 0.6) {
				continue;
			}
			float len = mix(12.0, 28.0, hash(vec2(fi, 6.0)));
			float v = mod(p.x + elapsed * streak_speed + hash(vec2(fi, 7.0)) * 60.0, 44.0);
			if (v > len || noise > back * 1.3) {
				continue;
			}
			float k = v / len;
			if (k > 0.7) {
				level = max(level, 2);
			} else if (k > 0.3 || checker) {
				level = max(level, 1);
			}
		}
	}

	if (level > 0 && noise > min(appear, fade) * 1.3) {
		level = 0;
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
