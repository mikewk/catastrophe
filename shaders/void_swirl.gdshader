shader_type canvas_item;
// A swirl of dark purple smoke: a bat_void's teleport target. Spiral arms
// wind in toward a dark core, turning faster and growing denser as
// `intensity` rises (0-1). Drawn on a square ColorRect, UV 0-1.

uniform float intensity : hint_range(0.0, 1.0) = 0.3;
uniform vec4 dark : source_color = vec4(0.16, 0.04, 0.26, 1.0);
uniform vec4 glow : source_color = vec4(0.62, 0.36, 0.9, 1.0);
// Chunky pixels to match the art: the swirl is drawn on this many cells across.
uniform float pixels = 24.0;

void fragment() {
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spin = TIME * (3.0 + 7.0 * intensity);
	// Three arms that wind tighter toward the middle.
	float arms = 0.5 + 0.5 * sin(3.0 * a + 9.0 * r - spin);
	float reach = 0.55 + 0.4 * intensity;  // grows as it charges
	float body = smoothstep(reach, reach * 0.35, r);
	float core = smoothstep(0.32 * reach, 0.0, r);
	float density = body * mix(0.25, 1.0, arms) * (0.45 + 0.55 * intensity) + core * intensity;
	// Lighter edges on the arms so it reads over dark walls.
	float rim = body * smoothstep(0.55, 0.9, arms) * (1.0 - core) * (0.35 + 0.65 * intensity);
	vec3 col = mix(dark.rgb, glow.rgb, rim);
	float alpha = clamp(density, 0.0, 1.0) * (0.55 + 0.45 * intensity);
	// Hard alpha steps, pixel-art style.
	alpha = floor(alpha * 5.0 + 0.5) / 5.0;
	COLOR = vec4(col, alpha);
}
