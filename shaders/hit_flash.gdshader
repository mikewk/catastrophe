shader_type canvas_item;
// Washes a sprite with a solid colour while `flash` is up, keeping its
// silhouette. Enemies use it for a frame or two each time they're hit.
//
// `aura` (0-1) draws a charging aura: a glowing outline round the sprite and
// a tint over it, pulsing faster and growing (1 to 2 px) as it nears 1. An
// enemy readying an attack (an ooze_brine winding up a spit) raises it.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.957, 0.839, 1.0);
uniform float aura : hint_range(0.0, 1.0) = 0.0;
uniform vec4 aura_color : source_color = vec4(0.7, 1.0, 1.0, 1.0);
// Hides the part of the sprite past a line across the world, at height
// `clip_y`: clip_mode 1 hides below it (a hand buried in the floor, its
// fingertips poking up), 2 above it (a hand hidden in a ceiling).
uniform int clip_mode = 0;
uniform float clip_y = 0.0;
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

const vec2 DIRS[8] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
		vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071), vec2(0.7071, -0.7071), vec2(-0.7071, -0.7071));

void fragment() {
	if ((clip_mode == 1 && world_pos.y > clip_y) || (clip_mode == 2 && world_pos.y < clip_y)) {
		discard;
	}
	if (aura > 0.0) {
		// How much sprite there is within the aura's reach of this pixel.
		float reach = 1.0 + aura;
		float near = 0.0;
		for (int i = 0; i < 8; i++) {
			near = max(near, texture(TEXTURE, UV + DIRS[i] * TEXTURE_PIXEL_SIZE * reach).a);
			near = max(near, texture(TEXTURE, UV + DIRS[i] * TEXTURE_PIXEL_SIZE).a);
		}
		float pulse = 0.7 + 0.3 * sin(TIME * (8.0 + 18.0 * aura));
		float glow = min(1.0, 1.4 * near * (1.0 - COLOR.a) * aura * pulse);
		vec3 tinted = mix(COLOR.rgb, aura_color.rgb, 0.4 * aura * pulse);
		// The sprite over its glow.
		COLOR = vec4(mix(aura_color.rgb, tinted, COLOR.a), max(COLOR.a, glow));
	}
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
