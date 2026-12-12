shader_type canvas_item;
render_mode unshaded;
// Spin special: arms of cyan energy whirl round the cat, each trailing a
// dissolving tail, with a dithered swirl inside the ring. Drawn on a blank
// quad centred on the cat's body by ShaderBurst.
//
// The arms turn clockwise on screen; the node is mirrored to turn the other
// way. Colours are stepped into three bands to sit with the pixel art.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 energy_color : source_color = vec4(0.498, 0.847, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.239, 0.608, 0.914, 0.75);
// Radius of the ring once it has opened out, in pixels.
uniform float radius = 24.0;
// Full turns the arms make over the spin.
uniform float turns = 1.4;
// Length of each arm's tail, in radians.
uniform float trail = 2.6;
uniform int arm_count = 2;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);

	// The ring snaps open over the first fifth of the spin.
	float grow = 1.0 - pow(1.0 - min(progress * 5.0, 1.0), 2.0);
	float ring = radius * mix(0.45, 1.0, grow);
	float head = progress * turns * TAU;
	// Everything dissolves over the last part of the spin, or when cut short.
	float life = min(fade, 1.0 - smoothstep(0.78, 0.96, progress));
	float noise = hash(px + floor(progress * 20.0) * 5.1);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;

	int level = 0; // 0 none, 1 glow, 2 energy, 3 core
	for (int i = 0; i < arm_count; i++) {
		float rel = mod(head + float(i) * TAU / float(arm_count) - a, TAU);
		if (rel > trail) {
			continue;
		}
		// 1 at the head of the arm, 0 at the end of its tail.
		float k = 1.0 - rel / trail;
		if (noise > k * 1.8 * life) {
			continue;
		}
		// The tail spirals in a little behind the head.
		float dist = abs(r - (ring - (1.0 - k) * 3.0));
		float w = mix(0.5, 2.6, k);
		if (dist < w * 0.5 && k > 0.7) {
			level = max(level, 3);
		} else if (dist < w) {
			level = max(level, 2);
		} else if (dist < w + 1.2) {
			level = max(level, 1);
		} else if (k > 0.55 && r > ring - 9.0 && r < ring - 2.0 && checker) {
			level = max(level, 1); // swirl inside the ring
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
