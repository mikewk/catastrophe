shader_type canvas_item;
render_mode unshaded;
// Three claw marks raked through the air, drawn on a blank quad by ShaderBurst.
//
// In the quad's own space the claws face +x and sweep from the top to the
// bottom; the node is flipped or rotated for the other directions. Samples snap
// to screen pixels, and colours are stepped to three bands
// (core, claw, glow) so the effect sits with the pixel art.

// 0 -> 1 over the life of the slash (set by ShaderBurst).
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 claw_color : source_color = vec4(1.0, 0.957, 0.839, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.663, 0.392, 0.75);
// Hitbox dimensions in the local direction of the slash.
uniform bool overhead = false;
uniform vec2 extent = vec2(28.0, 32.0);
// Radius of each of the three claw marks, in pixels.
uniform vec3 radii = vec3(14.0, 18.5, 23.0);
// Half the angle the claws rake through, in degrees.
uniform float half_span = 46.0;
// Widest a claw mark gets, in pixels.
uniform float thickness = 2.0;
// Fraction of the sweep lit at once; the rest has faded or not arrived yet.
uniform float trail = 0.8;
// How far each claw lags the one inside it (fraction of the sweep).
uniform float claw_stagger = 0.07;
// Strength of the dithered motion smear between the claws (0 = off).
uniform float smear : hint_range(0.0, 1.0) = 0.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV * extent) + 0.5;
	// Fit the original arc to the hitbox. The outer claw peaks at radius
	// 23, with one pixel of bright edge. Keep the dither at pixel scale.
	vec2 d = vec2(mix(8.0, 24.0, px.x / extent.x), (px.y / extent.y - 0.5) * 32.0);
	float r = length(d);
	float span = radians(half_span);
	// Position along the sweep: 0 at the top end, 1 at the bottom end.
	float t = (atan(d.y, d.x) + span) / (2.0 * span);

	// The lit window runs from `tail` to `head`; it enters at the top and
	// leaves past the bottom, so the slash is gone when progress reaches 1.
	float head = progress * (1.0 + trail);
	float tail = head - trail;
	// Per-pixel noise that changes a few times over the slash: the fading
	// tail breaks up into sparkles instead of dimming smoothly.
	float noise = hash(px + floor(progress * 14.0) * 7.31);

	int level = 0; // 0 none, 1 glow, 2 claw, 3 core
	if (overhead) {
		// One crescent across the cat. Local x points up after rotation.
		float across = px.y / extent.y;
		float along = 2.0 * across - 1.0;
		float taper = 1.0 - along * along;
		float edge = extent.x * (1.0 - 0.90 * along * along);
		float depth = edge - px.x;
		float width = min(9.0, extent.x * 0.25) * taper;
		float sweep = progress * 1.65 - across;
		if (sweep >= 0.0 && sweep <= 0.65 && depth >= -0.5 && depth <= width + 1.0) {
			if (noise < (0.65 - sweep) * 3.5) {
				level = depth < 0.0 || depth > width ? 1 : (depth < width * 0.4 ? 3 : 2);
			}
		}
	}
	for (int i = 0; i < 3; i++) {
		if (overhead) { break; }
		float ti = t + float(i - 1) * claw_stagger;
		if (ti < 0.0 || ti > 1.0 || ti > head || ti < tail) {
			continue;
		}
		// 1 at the leading edge, 0 at the tail.
		float k = (ti - tail) / trail;
		// Taper the mark towards both ends; the middle claw is the longest.
		float len_scale = i == 1 ? 1.0 : 0.86;
		float env = sin(3.14159 * clamp((ti - 0.5) / len_scale + 0.5, 0.0, 1.0));
		float w = thickness * pow(env, 0.6) * mix(0.45, 1.0, k);
		float dist = abs(r - radii[i]);
		if (noise > k * 1.7) {
			continue; // dissolve the tail
		}
		if (dist < w * 0.5 && k > 0.55) {
			level = max(level, 3);
		} else if (dist < w) {
			level = max(level, 2);
		} else if (dist < w + 1.0) {
			level = max(level, 1);
		}
	}

	// Motion smear: a checkerboard of glow between the claws, just behind
	// the leading edge.
	if (!overhead && level == 0 && smear > 0.0 && r > radii.x && r < radii.z) {
		float k = (t - tail) / trail;
		bool checker = mod(px.x + px.y, 2.0) < 1.0;
		if (t >= 0.0 && t <= head && k > 1.0 - 0.3 * smear && checker) {
			level = 1;
		}
	}

	if (level == 3) {
		COLOR = core_color;
	} else if (level == 2) {
		COLOR = claw_color;
	} else if (level == 1) {
		COLOR = glow_color;
	} else {
		COLOR = vec4(0.0);
	}
}
