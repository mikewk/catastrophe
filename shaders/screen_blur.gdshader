shader_type canvas_item;
// What's behind, out of focus and darkened (the fast travel map's backdrop).
// `amount` 0-1 brings it in.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float radius = 7.0; // px
uniform vec4 tint : source_color = vec4(0.03, 0.02, 0.06, 0.5);

void fragment() {
	// Samples on a spiral, evenly spread over a disc.
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 28; i++) {
		float r = sqrt((float(i) + 0.5) / 28.0) * radius * amount;
		float a = float(i) * 2.39996;
		sum += texture(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * SCREEN_PIXEL_SIZE).rgb;
	}
	COLOR = vec4(mix(sum / 28.0, tint.rgb, tint.a * amount), 1.0);
}
