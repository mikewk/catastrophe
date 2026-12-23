shader_type canvas_item;

// Compare the original texel before applying poison, curse, fade, etc.
uniform vec4 key_dark : source_color;
uniform vec4 key_light : source_color;
uniform vec4 eye_dark : source_color;
uniform vec4 eye_light : source_color;

// Healing in a HealingBeam: 0-1 how strongly it shows, and how bright the
// flash is as its hearts fill. A sheen sweeps up the cat in a shaft of sun;
// ripples rise through it in a curtain of light. Both give it a bright edge.
uniform float heal = 0.0;
uniform float heal_flash = 0.0;
uniform float heal_time = 0.0;
uniform bool heal_ripples = false;
uniform vec4 heal_color : source_color = vec4(1.0);
uniform vec4 heal_bright : source_color = vec4(1.0);

varying vec4 tint;
varying vec2 at;

void vertex() {
	tint = COLOR;
	at = VERTEX;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (distance(texel.rgb, key_dark.rgb) < 0.003) {
		texel.rgb = eye_dark.rgb;
	} else if (distance(texel.rgb, key_light.rgb) < 0.003) {
		texel.rgb = eye_light.rgb;
	}
	vec4 c = texel * tint;
	if (heal > 0.0 || heal_flash > 0.0) {
		float up = 14.0 - at.y; // px up from its paws
		vec3 light;
		float edge_light;
		if (heal_ripples) {
			float s = fract(up / 11.0 - heal_time * 1.3 + sin(at.x * 0.25) * 0.12);
			light = mix(heal_color.rgb, vec3(1.0, 0.6, 0.72), 0.4) * step(0.68, s) * 0.42 + heal_color.rgb * 0.1;
			edge_light = 0.5;
		} else {
			float s = abs(up - (fract(heal_time * 0.9) * 44.0 - 6.0) + at.x * 0.3);
			light = heal_bright.rgb * (step(s, 3.0) * 0.55 + step(s, 6.0) * 0.2) + heal_color.rgb * 0.12;
			edge_light = 0.55;
		}
		c.rgb += light * heal * c.a;
		c.rgb = mix(c.rgb, heal_bright.rgb, heal_flash * 0.85);
		if (texel.a < 0.5) {
			float near = max(max(texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a, texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a),
					max(texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a, texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a));
			if (near > 0.5) {
				c = vec4(heal_bright.rgb, max(edge_light * heal, heal_flash) * tint.a);
			}
		}
	}
	COLOR = c;
}
