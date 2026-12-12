shader_type canvas_item;
render_mode unshaded;
// Pounce special, held for the whole dive: a flickering chevron of cyan
// energy at the cat's paws and speed streaks rushing up past its body. Drawn
// by ShaderBurst on a blank quad centred on the cat's body, +y pointing down
// the dive.

uniform float elapsed = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 energy_color : source_color = vec4(0.498, 0.847, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.239, 0.608, 0.914, 0.75);
// How fast the streaks rush past, in pixels per second.
uniform float streak_speed = 300.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	float appear = min(elapsed * 20.0, 1.0);
	float noise = hash(px + floor(elapsed * 30.0) * 3.3);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;
	int level = 0; // 0 none, 1 glow, 2 energy, 3 core

	// Chevron at the paws, its glow pulsing every couple of frames.
	float flick = step(0.5, fract(elapsed * 15.0));
	float d = min(segment(p, vec2(-9.0, 12.0), vec2(0.0, 22.0)),
			segment(p, vec2(9.0, 12.0), vec2(0.0, 22.0)));
	if (d < 0.6) {
		level = 3;
	} else if (d < 1.5) {
		level = 2;
	} else if (d < 2.5 + flick) {
		level = 1;
	}

	// Speed streaks: thin columns scrolling upward, brightest at their
	// lower end and thinning out towards the top of the quad.
	float height = smoothstep(-size.y * 0.5, -6.0, p.y);
	if (p.y < 10.0) {
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float x = -9.0 + fi * 3.6 + (hash(vec2(fi, 1.0)) - 0.5) * 1.5;
			if (abs(p.x - x) > 0.6) {
				continue;
			}
			float len = mix(10.0, 24.0, hash(vec2(fi, 2.0)));
			float v = mod(p.y + elapsed * streak_speed + hash(vec2(fi, 3.0)) * 60.0, 40.0);
			if (v > len || noise > height * 1.3) {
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
