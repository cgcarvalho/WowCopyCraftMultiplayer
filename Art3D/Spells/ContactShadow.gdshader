shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float radius = length(UV-vec2(.5))*2.;
	ALBEDO = vec3(.025,.03,.055);
	ALPHA = (1.-smoothstep(.12,1.,radius))*.30;
}
