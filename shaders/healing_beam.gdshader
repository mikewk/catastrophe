shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// A HealingBeam's light, in 2 px pixels like the zone art. Outdoors a shaft of
// sun, narrow at the top and spreading; indoors a curtain of light, rippling.
// Colours come from the beam's zone. It's laid on part tint, part light, so it
// shows on pale walls as well as dark ones.

uniform bool curtain;
uniform vec2 area = vec2(128.0, 200.0); // the quad, px
uniform float ground = 14.0;            // px of it below the floor line
uniform float tall = 150.0;             // floor to top, px
uniform bool open_top;                  // nothing up there: it fades out
uniform float time;
uniform float healing : hint_range(0.0, 1.0); // a cat's being healed in it
uniform float burst : hint_range(0.0, 1.0);   // its hearts have just filled
uniform float rest : hint_range(0.0, 1.0);    // no hearts to heal: dimmer
uniform vec4 color : source_color;
uniform vec4 bright : source_color;

float chance(float x) {
	return fract(sin(x * 91.7) * 4375.5);
}

float noise(float x) {
	float f = fract(x);
	return mix(chance(floor(x)), chance(floor(x) + 1.0), f * f * (3.0 - 2.0 * f));
}

float stepped(float v, float n) {
	return floor(v * n + 0.5) / n;
}

float pool(vec2 p, float rx, float ry) {
	return 1.0 - length(vec2(p.x / rx, p.y / ry));
}

void fragment() {
	// px from the floor under its middle, y up.
	vec2 p = floor(UV * area / 2.0) * 2.0 + 1.0;
	p = vec2(p.x - area.x / 2.0, area.y - ground - p.y);
	float air = step(0.0, p.y) * step(p.y, tall);
	float up = clamp(p.y / tall, 0.0, 1.0);
	float a;
	vec3 c;
	if (curtain) {
		float edge = 1.0 - smoothstep(26.0, 34.0, abs(p.x + 4.0 * sin(p.y * 0.05 + time * 1.4)));
		float folds = 0.0;
		for (int i = 0; i < 3; i++) {
			float f = float(i);
			float fold = p.x * (0.16 + 0.05 * f) + 1.6 * sin(p.y * (0.030 + 0.01 * f) - time * (1.2 + 0.5 * f) + f * 2.0);
			folds += pow(0.5 + 0.5 * sin(fold), 5.0);
		}
		folds = stepped(folds / 2.0, 6.0);
		float wave = smoothstep(0.7, 1.0, fract(-p.y / 60.0 + time * 0.9)) * healing;
		a = edge * air * (0.35 + 0.65 * smoothstep(150.0, 10.0, p.y)) * (0.16 + folds * 0.75 + wave * 0.22);
		a *= (1.0 + 1.2 * burst) * (1.0 - 0.45 * rest);
		if (open_top) {
			a *= 1.0 - smoothstep(0.6, 1.0, up);
		}
		a += step(0.0, pool(p, 34.0, 5.0)) * 0.42;
		vec3 low = mix(color.rgb, vec3(1.0, 0.62, 0.72), 0.35);
		c = mix(mix(low, color.rgb, smoothstep(0.0, 80.0, p.y)), bright.rgb, clamp(folds * 0.6, 0.0, 0.7));
	} else {
		float w = mix(29.0, 4.0, up) * (1.0 + 0.08 * healing + 0.40 * burst - 0.18 * rest);
		float x = p.x / w;
		float off = abs(x);
		float body = 0.17 + step(off, 0.72) * 0.13 + step(off, 0.38) * 0.13;
		// Streaks that fan out with it.
		body *= 0.8 + 1.1 * stepped(noise(x * 6.0 + time * 0.7 + 40.0) * noise(x * 3.6 - time * 0.5 + 90.0), 5.0);
		body += step(0.9, off) * 0.22;
		body *= mix(0.92, 1.9, up * up);
		body += smoothstep(0.75, 1.0, fract(p.y / 46.0 + time * 1.3)) * 0.18 * healing;
		a = step(off, 1.0) * air * body * (1.0 - 0.45 * rest) * (1.0 + 0.45 * burst);
		if (open_top) {
			a *= 1.0 - smoothstep(0.55, 1.0, up);
		} else {
			// The gap it comes in by.
			float glow = 1.0 - length((p - vec2(0.0, tall)) / vec2(20.0, 13.0));
			a += max(stepped(glow, 5.0), 0.0) * 0.5 * (1.0 - 0.4 * rest) * step(p.y, tall);
		}
		float q = pool(p, w * 1.3, 7.0);
		a += step(0.0, q) * 0.35 + step(0.4, q) * 0.3;
		c = mix(color.rgb, bright.rgb, clamp(a * 0.7, 0.0, 0.85));
	}
	a = clamp(a, 0.0, 1.0);
	COLOR = vec4(c * a, a * 0.78);
}
