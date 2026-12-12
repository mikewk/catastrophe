shader_type canvas_item;
// Washes a sprite with a solid colour while `flash` is up, keeping its
// silhouette. Enemies use it for a frame or two each time they're hit.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.957, 0.839, 1.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
