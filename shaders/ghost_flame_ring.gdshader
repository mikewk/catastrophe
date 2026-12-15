shader_type canvas_item;
// A ghost_void's blast: a ring of purple flame racing outward. `radius`
// (0-1 of `edge`) is where the ring is; flames lick outward from it, hot
// lavender at the front fading to dark purple. `fade` dims it out at the end.

uniform float radius : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float edge = 0.9;
uniform float width = 0.2;
uniform vec4 hot : source_color = vec4(0.95, 0.8, 1.0, 1.0);
uniform vec4 flame : source_color = vec4(0.66, 0.3, 0.95, 1.0);
uniform vec4 smoke : source_color = vec4(0.25, 0.06, 0.4, 1.0);
uniform float pixels = 64.0;

void fragment() {
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p) / edge;
	float a = atan(p.y, p.x);
	// Flickering tongues of flame round the ring, uneven and jumpy, and a
	// little taller on top (flames rise).
	float lick = 0.5 + 0.22 * sin(a * 13.0 + TIME * 19.0) + 0.18 * sin(a * 7.0 - TIME * 13.0)
			+ 0.1 * sin(a * 29.0 + TIME * 31.0);
	lick = lick * lick;
	float height = width * (0.35 + 1.9 * lick) * (1.0 + 0.35 * max(-p.y, 0.0));
	float d = r - radius;  // behind the ring < 0 < ahead of it
	float band = smoothstep(-width * 0.6, 0.0, d) * (1.0 - smoothstep(0.0, height, d));
	float heat = clamp(1.0 - abs(d) / max(height, 0.001), 0.0, 1.0);
	vec3 col = mix(smoke.rgb, flame.rgb, smoothstep(0.0, 0.5, heat));
	col = mix(col, hot.rgb, smoothstep(0.7, 1.0, heat));
	float alpha = band * fade;
	alpha = floor(alpha * 5.0 + 0.5) / 5.0;
	COLOR = vec4(col, alpha);
}
