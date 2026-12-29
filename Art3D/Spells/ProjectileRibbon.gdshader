shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float emission_strength = 3.2;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool use_vertex_color = false;
varying vec4 ribbon_color;

void vertex() {
	ribbon_color = COLOR;
}

void fragment() {
	vec4 color = use_vertex_color ? ribbon_color : tint;
	float cross_section = 1.0 - abs(UV.x * 2.0 - 1.0);
	float edge = use_vertex_color ? 1.0 : smoothstep(0.0, 0.7, cross_section);
	float core = use_vertex_color ? 0.1 : pow(max(0.0, cross_section), 6.0);
	float tail = use_vertex_color ? 1.0 : pow(1.0 - UV.y, 0.8);
	float alpha = clamp(color.a * edge * tail * opacity, 0.0, 1.0);
	if (alpha < 0.004) { discard; }
	ALBEDO = color.rgb;
	EMISSION = mix(color.rgb, vec3(1.0), core * 0.22) * emission_strength;
	ALPHA = alpha;
}
