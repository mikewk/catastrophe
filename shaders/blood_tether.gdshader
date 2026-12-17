shader_type canvas_item;
// shade_blood's tether: a soft, continuous ribbon of red cloud along the
// path it's about to take (drawn on a Line2D, UVs stretched along it).
// The cloud's texture is fixed in the world, not along the line, so as the
// path grows and the shade moves it doesn't swim or flicker from one frame to
// the next; it only drifts slowly. Its edges fade out softly across the
// ribbon's width, and it thins out toward both ends.

uniform vec4 light : source_color = vec4(0.92, 0.16, 0.18, 0.55);
uniform vec4 dark : source_color = vec4(0.5, 0.03, 0.07, 0.6);
// Size of the cloud's billows, in px.
uniform float billow = 9.0;
// How fast the cloud drifts, in px a second.
uniform vec2 drift = vec2(2.0, -1.2);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth value noise.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// 0 down the middle of the ribbon, 1 at its edges: a soft falloff.
	float across = abs(UV.y - 0.5) * 2.0;
	float body = exp(-across * across * 3.5) * (1.0 - smoothstep(0.6, 1.0, across));
	vec2 q = (world + drift * TIME) / billow;
	float n = noise(q) * 0.6 + noise(q * 2.1 + vec2(5.2, 1.3)) * 0.4;
	// Billows that come and go along it, but never break it apart.
	float cloud = mix(0.45, 1.0, smoothstep(0.2, 0.8, n));
	float ends = smoothstep(0.0, 0.1, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	vec4 c = mix(dark, light, smoothstep(0.3, 0.75, n));
	COLOR = vec4(c.rgb, c.a * body * cloud * ends);
}
