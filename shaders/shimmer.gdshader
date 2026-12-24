shader_type canvas_item;
// Something the cat hasn't had a look at yet (Shimmer): a soft sheen that
// slides across it now and then, on top of the faintest warmth. Quieter and
// slower than a hazard's glint. Visual only, so on the shader's own clock.

uniform float period = 3.2;
uniform float speed = 70.0;
uniform float band = 16.0;
uniform vec4 sheen : source_color = vec4(1.0, 0.95, 0.78, 0.32);
// Where along its way it is at the start, so neighbours don't go together.
uniform float offset = 0.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR; // its texture is in it already
	vec2 at = floor(world / 2.0) * 2.0; // in the zone art's own pixels
	float along = at.x - at.y * 0.6 + offset;
	float sweep = mod(TIME * speed - along, period * speed);
	float g = 1.0 - smoothstep(0.0, band, abs(sweep - band));
	g = floor(g * 4.0 + 0.5) / 4.0;
	float warm = 0.05 + 0.03 * sin(TIME * 2.0 + offset);
	c.rgb = mix(c.rgb, sheen.rgb, clamp(g * sheen.a + warm, 0.0, 1.0));
	COLOR = c;
}
