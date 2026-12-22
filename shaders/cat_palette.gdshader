shader_type canvas_item;

// Compare the original texel before applying poison, curse, fade, etc.
uniform vec4 key_dark : source_color;
uniform vec4 key_light : source_color;
uniform vec4 eye_dark : source_color;
uniform vec4 eye_light : source_color;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (distance(texel.rgb, key_dark.rgb) < 0.003) {
		texel.rgb = eye_dark.rgb;
	} else if (distance(texel.rgb, key_light.rgb) < 0.003) {
		texel.rgb = eye_light.rgb;
	}
	COLOR = texel * tint;
}
