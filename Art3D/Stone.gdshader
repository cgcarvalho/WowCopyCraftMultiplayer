shader_type spatial;
uniform vec4 stone_color : source_color = vec4(0.2, 0.25, 0.28, 1.0);
varying vec3 world_point;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() { world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float grain = hash(floor(world_point * 85.0));
	float patches = hash(floor(world_point * 6.0));
	ALBEDO = stone_color.rgb * (0.72 + grain * 0.16 + patches * 0.12);
	ROUGHNESS = 0.92;
}
