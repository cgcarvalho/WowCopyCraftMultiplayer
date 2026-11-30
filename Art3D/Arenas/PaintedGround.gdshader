shader_type spatial;
// One continuous authored layout per arena, with lighting-reactive surface relief.
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief_strength = 3.2;
uniform float base_roughness = .88;
uniform float dampness = 0.;
uniform float color_saturation = 1.;
varying vec3 world_point;
float height_at(vec2 uv) { return dot(texture(ground_albedo,uv).rgb,vec3(.299,.587,.114)); }
void vertex() { world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
	vec2 uv=(world_point.xz+vec2(11.45,8.45))/vec2(22.9,16.9);
	vec3 color=texture(ground_albedo,uv).rgb;
	color=mix(vec3(dot(color,vec3(.299,.587,.114))),color,color_saturation);
	vec2 step_uv=1./vec2(textureSize(ground_albedo,0));
	float x=(height_at(uv-step_uv*vec2(1,0))-height_at(uv+step_uv*vec2(1,0)))*relief_strength;
	float y=(height_at(uv-step_uv*vec2(0,1))-height_at(uv+step_uv*vec2(0,1)))*relief_strength;
	NORMAL_MAP=normalize(vec3(x,y,1.))*.5+.5;
	float luminance=dot(color,vec3(.299,.587,.114));
	ALBEDO=color;
	AO=mix(.76,1.,smoothstep(.025,.22,luminance));
	ROUGHNESS=clamp(base_roughness-luminance*.10-dampness*(.5+.5*sin(world_point.x*.47+sin(world_point.z))),.38,.98);
	SPECULAR=.32;
}
