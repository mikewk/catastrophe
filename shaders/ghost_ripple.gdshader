shader_type canvas_item;
// A ghost_void's blast telegraph: a see-through purple disc filling the
// whole blast area, with ripples running outward and a firmer rim at its
// edge. `progress` (0-1) is how far through the wind-up it is: the ripples
// quicken and the disc darkens as the blast nears. Drawn on a square
// ColorRect; the blast's edge is at `edge` of the half-size.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float edge = 0.9;
// How far the disc has spread out from the ghost (0-1): it grows out to the
// blast's edge at the start of the wind-up.
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.58, 0.32, 0.9, 1.0);
uniform vec4 rim_tint : source_color = vec4(0.78, 0.55, 1.0, 1.0);
// Chunky pixels to match the art.
uniform float pixels = 64.0;

void fragment() {
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	float r = length(uv * 2.0 - 1.0) / (edge * max(grow, 0.001));
	if (r > 1.0) {
		COLOR = vec4(0.0);
	} else {
		float speed = 3.0 + 9.0 * progress;
		float ripples = 0.5 + 0.5 * sin(r * 16.0 - TIME * speed);
		float fill = (0.1 + 0.18 * progress) * mix(0.45, 1.0, ripples);
		// A rim at the very edge, so the area's limit is clear.
		float rim = smoothstep(0.86, 0.98, r) * (0.45 + 0.35 * progress);
		vec3 col = mix(tint.rgb, rim_tint.rgb, step(0.01, rim));
		float alpha = max(fill, rim);
		alpha = floor(alpha * 10.0 + 0.5) / 10.0;
		COLOR = vec4(col, alpha);
	}
}
