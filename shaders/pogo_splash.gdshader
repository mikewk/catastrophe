shader_type canvas_item;
render_mode unshaded;

// Five short sparks fan up from the point of contact in world space.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5 - 0.5 / TEXTURE_PIXEL_SIZE;
	COLOR = vec4(0.0);
	for (int i = -2; i <= 2; i++) {
		float lane = float(i);
		vec2 velocity = vec2(10.0 * lane, -22.0 + 5.0 * abs(lane));
		vec2 tip = velocity * progress + vec2(0.0, 8.0 * progress * progress);
		vec2 streak = normalize(velocity) * (5.0 - 4.0 * progress);
		vec2 d = tip - p;
		float t = clamp(dot(d, streak) / dot(streak, streak), 0.0, 1.0);
		if (length(d - t * streak) < 1.25 * (1.0 - progress * progress)) {
			COLOR = mix(vec4(1.0, 0.97, 0.84, 1.0), vec4(1.0, 0.65, 0.32, 1.0), t);
		}
	}
}
