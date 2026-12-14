shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform vec4 part_tint : source_color = vec4(1.0);
instance uniform float part_alpha = 1.0;
void fragment() {
	ALBEDO = part_tint.rgb;
	EMISSION = part_tint.rgb * 1.4;
	ALPHA = part_alpha;
}
