shader_type canvas_item;
// Every hazard's telegraph (Spikes): a sharp white glint that runs along
// rows of hazards every `period` seconds. Its phase goes by world position,
// so the glint travels from hazard to hazard along a row (and up a wall).
// Visual only, so it runs on the shader's own clock (TIME).

uniform float period = 2.5;
// How fast the glint travels, px/s.
uniform float speed = 260.0;
// Its width, px.
uniform float band = 7.0;
uniform vec4 glint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float along = world.x + world.y * 0.5;
	float sweep = mod(TIME * speed - along, period * speed);
	float g = 1.0 - smoothstep(0.0, band, abs(sweep - band));
	c.rgb = mix(c.rgb, glint.rgb, g * glint.a * step(0.01, c.a));
	COLOR = c;
}
