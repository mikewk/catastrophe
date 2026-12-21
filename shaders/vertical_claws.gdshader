shader_type canvas_item;
render_mode unshaded;

// Local +x points away from the cat. Scale the arc depth and spacing
// together on modified upward swings, keeping the edges pixel sharp.
uniform vec2 extent = vec2(37.0, 24.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px = floor(UV * extent) + 0.5;
	float across = px.y / extent.y;
	float side = 2.0 * across - 1.0;
	float arc = extent.x * (1.0 - 0.38 * side * side);
	float spacing = extent.x * (6.0 / 37.0);
	float width = min(3.0, spacing * 0.55) * sin(3.141593 * across);
	COLOR = vec4(0.0);
	for (int i = 0; i < 3; i++) {
		float age = 2.1 * progress - across - float(i) * 0.05;
		float depth = arc - spacing * float(i) - px.x;
		if (age >= 0.0 && age < 1.0 && depth >= -0.5 && depth < width + 0.65) {
			COLOR = depth > width ? vec4(1.0, 0.70, 0.42, 1.0)
					: mix(vec4(1.0), vec4(1.0, 0.95, 0.78, 1.0), age);
		}
	}
}
