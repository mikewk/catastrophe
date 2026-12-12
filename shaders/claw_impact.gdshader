shader_type canvas_item;
render_mode unshaded;
// Where a scratch lands: three claw gashes across the target, a burst of
// sparks and an expanding ring. Drawn on a blank quad by ShaderBurst, one
// texel per screen pixel, in the same three colour bands as the slash.

// 0 -> 1 over the life of the impact (set by ShaderBurst).
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 claw_color : source_color = vec4(1.0, 0.957, 0.839, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.663, 0.392, 0.75);
// Direction the gashes run, in radians (0 = left to right).
uniform float gash_angle = 0.9;
// Varies the spark directions between impacts.
uniform float seed = 0.0;
uniform int spark_count = 5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Distance from p to the segment a-b.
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
	float r = length(p);
	float ease = 1.0 - pow(1.0 - progress, 3.0);
	float noise = hash(px + floor(progress * 12.0) * 3.7);
	int level = 0; // 0 none, 1 glow, 2 claw, 3 core

	// Gashes: three parallel cuts that open fast, then fade from the ends in.
	vec2 along = vec2(cos(gash_angle), sin(gash_angle));
	vec2 across = vec2(-along.y, along.x);
	float gash_life = 1.0 - smoothstep(0.35, 0.75, progress);
	float gash_len = 7.0 * min(progress * 6.0, 1.0) * mix(0.4, 1.0, gash_life);
	for (int i = 0; i < 3; i++) {
		vec2 offset = across * float(i - 1) * 3.5 + along * float(i - 1) * -1.0;
		float d = segment(p, offset - along * gash_len, offset + along * gash_len);
		if (gash_life <= 0.0 || noise > gash_life * 1.5) {
			continue;
		}
		if (d < 0.5) {
			level = max(level, progress < 0.25 ? 3 : 2);
		} else if (d < 1.5) {
			level = max(level, 1);
		}
	}

	// Sparks: short streaks flying outward from the centre.
	float a = atan(p.y, p.x);
	float spark_life = 1.0 - smoothstep(0.3, 0.9, progress);
	for (int i = 0; i < spark_count; i++) {
		float fi = float(i);
		float dir = (fi + hash(vec2(fi, seed)) * 0.6) / float(spark_count) * 6.28318 + seed;
		vec2 v = vec2(cos(dir), sin(dir));
		float reach = mix(6.0, 13.0, hash(vec2(seed, fi + 4.0))) * ease;
		float d = segment(p, v * reach * 0.55, v * reach);
		if (spark_life > 0.0 && noise < spark_life * 1.4 && d < 0.6) {
			level = max(level, progress < 0.35 ? 2 : 1);
		}
	}

	// Ring: thin, quick, dithered as it fades.
	float ring_r = mix(3.0, 12.0, ease);
	float ring_life = 1.0 - smoothstep(0.2, 0.7, progress);
	bool checker = mod(px.x + px.y, 2.0) < 1.0;
	if (abs(r - ring_r) < 0.6 && ring_life > 0.0 && (ring_life > 0.5 || checker)) {
		level = max(level, 1);
	}

	// A one-frame flash at the very centre.
	if (progress < 0.12 && r < 3.5) {
		level = 3;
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
