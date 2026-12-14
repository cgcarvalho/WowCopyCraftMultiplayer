shader_type spatial;
#include "res://Art3D/Arenas/Occlusion3D.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.);
uniform vec4 glow : source_color = vec4(0.);
uniform float energy = 1.;
uniform float material_metallic = 0.;
uniform float material_roughness = .8;
uniform float material_specular = .5;
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform bool textured = false;
varying vec3 world_point;
void vertex() { world_point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment() {
	if (occlusion_hidden(world_point, FRAGCOORD.xy, INV_VIEW_MATRIX[3].xyz)) discard;
	ALBEDO = tint.rgb * (textured ? texture(surface_albedo, UV).rgb : vec3(1.));
	EMISSION = glow.rgb * energy;
	METALLIC = material_metallic;
	ROUGHNESS = material_roughness;
	SPECULAR = material_specular;
}
