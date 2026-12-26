shader_type canvas_item;
render_mode unshaded;
// Spin special: two great arcs, one off the front paws and one off the back,
// each raked by three claws. The tips hook outwards ahead of the arc, the
// tails spiral in and break up into sparks. Drawn on a blank quad centred on
// the cat's body by ShaderBurst.
//
// The arcs turn clockwise on screen; the node is mirrored to turn the other
// way. Colours are stepped into three bands to sit with the pixel art.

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
// Length of each arc, in radians.
uniform float trail = 2.25;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * size) + 0.5;
	vec2 p = px - size * 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);

	// Quick at first, slowing as it lands (CatVisual turns the cat the same).
	float eased = 1.0 - pow(1.0 - progress, 1.5);
	float head = start + eased * turns * TAU;
	// The claws fly out over the first fifth, and a little further at the end.
	float open = 1.0 - pow(1.0 - min(progress * 5.0, 1.0), 2.0);
	float ring = (radius - 3.0) * mix(0.5, 1.0, open) + 4.0 * smoothstep(0.75, 1.0, progress);
	float life = min(fade, 1.0 - smoothstep(0.76, 0.98, progress));
	float noise = hash(px + floor(progress * 20.0) * 5.1);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;

	int level = 0; // 0 none, 1 glow, 2 energy, 3 core
	// Both rakes fit within a half-turn. Fold the angle so each pixel
	// only evaluates the three claws of the nearest leading arc.
	float behind = mod(head - a, PI);
	for (int claw = 0; claw < 3; claw++) {
		// The middle claw leads and rakes longest and widest.
		float lag = claw == 1 ? 0.0 : (claw == 0 ? 0.16 : 0.22);
		float reach = trail * (claw == 1 ? 1.0 : 0.8);
		float rel = behind - lag;
		if (rel < 0.0 || rel > reach) {
			continue;
		}
		float k = 1.0 - rel / reach; // 1 at the tip, 0 at the tail
		if (noise > k * 2.0 * life) {
			continue;
		}
		// Tips hook outwards, tails spiral in.
		float at = ring - float(claw) * 5.5 - (1.0 - k) * 7.0 + 3.0 * exp(-rel * 7.0);
		float w = (claw == 1 ? 3.0 : 2.1) * pow(k, 0.7) * smoothstep(0.0, 0.3, rel + 0.05);
		float off = abs(r - at);
		if (off < w * 0.55 && k > 0.35) {
			level = max(level, 3);
		} else if (off < w) {
			level = max(level, 2);
		} else if (off < w + 1.1) {
			level = max(level, 1);
		}
	}
	// Short streaks peel away just outside the tips.
	float fleck = mod(behind + floor(r * 0.33) * 1.7, 0.57);
	if (r > ring + 4.0 && r < ring + 7.0 && behind < 1.65 &&
			fleck < 0.15 - (r - ring - 4.0) * 0.035 && noise < life * 0.85) {
		level = max(level, 2);
	}
	float k = 1.0 - behind / trail;
	if (k > 0.0) {
		// The air torn up between the claws, just behind the tips.
		if (level == 0 && checker && k > 0.62 && k < 0.95 && r < ring - 1.0 && r > ring - 15.0 && noise < life * 1.5) {
			level = 1;
		}
		// Sparks thrown off the outside.
		float flung = ring + 2.0 + (1.0 - k) * 7.0;
		vec2 cell = vec2(floor(a * 9.0), floor(eased * turns * 4.0));
		if (hash(cell) > 0.55 && k > 0.25 && abs(r - flung - hash(cell + 3.7) * 3.0) < 0.9 && abs(fract(a * 9.0) - 0.5) < 0.12 && life > 0.3) {
			level = max(level, k > 0.6 ? 3 : 2);
		}
	}

	COLOR = level == 3 ? core_color : level == 2 ? energy_color : level == 1 ? glow_color : vec4(0.0);
}
