shader_type canvas_item;
render_mode unshaded;
// Spin special: two broad crescents of energy, one off the front paws and one
// off the back, their leading edges torn into three claw points and their
// bodies scored by the claws' tracks. Drawn on a blank quad centred on the
// cat's body by ShaderBurst.
//
// They turn clockwise on screen; the node is mirrored to turn the other way.
// Colours are stepped into three bands to sit with the pixel art.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 energy_color : source_color = vec4(0.498, 0.847, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.239, 0.608, 0.914, 0.75);
// How far out the claws rake, in pixels: the hitbox's radius.
uniform float radius = 42.0;
// Full turns over the spin, and where the first arc's claws start.
uniform float turns = 2.0;
uniform float start = 0.55;
// Length of each crescent, in radians.
uniform float trail = 2.3;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float eased = 1.0 - pow(1.0 - progress, 1.5);
	float head = start + eased * turns * TAU;
	float open = 1.0 - pow(1.0 - min(progress * 5.0, 1.0), 2.0);
	float ring = radius * mix(0.5, 1.0, open) + 3.0 * smoothstep(0.75, 1.0, progress);
	float life = min(fade, 1.0 - smoothstep(0.76, 0.98, progress));
	float noise = hash(px + floor(progress * 20.0) * 5.1);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;

	int level = 0;
	for (int arm = 0; arm < 2; arm++) {
		float depth = ring - r; // in from the outer edge
		// Three claw points along the leading edge.
		float tooth = abs(fract(depth / 5.6) - 0.5) * 2.0;
		float rel = mod(head + float(arm) * PI - a, TAU) - 0.5 * tooth * smoothstep(0.0, 2.0, depth);
		if (rel < 0.0 || rel > trail || depth < 0.0) {
			continue;
		}
		float k = 1.0 - rel / trail;
		float thick = 17.0 * pow(k, 0.8);
		if (depth > thick || noise > k * 2.6 * life) {
			continue;
		}
		// The claws' tracks, cut right through behind each point.
		bool track = tooth > 0.72 && rel > 0.12 && depth > 1.5;
		if (track) {
			level = max(level, checker && k > 0.4 ? 1 : 0);
		} else if (depth < 1.8 || rel < 0.1) {
			level = max(level, 3);
		} else if (depth < thick * 0.62) {
			level = max(level, k > 0.72 && tooth < 0.3 ? 3 : 2);
		} else {
			level = max(level, 1);
		}
	}

	COLOR = level == 3 ? core_color : level == 2 ? energy_color : level == 1 ? glow_color : vec4(0.0);
}
