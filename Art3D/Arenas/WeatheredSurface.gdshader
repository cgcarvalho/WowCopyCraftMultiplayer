shader_type spatial;
render_mode cull_disabled;
#include "res://Art3D/Arenas/Occlusion3D.gdshaderinc"
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool textured = false;
uniform vec4 tint : source_color = vec4(1.);
uniform float material_metallic = 0.;
uniform float material_roughness = .8;
uniform float patina = 0.;
uniform float relief_strength = 1.6;
uniform int organic_kind = 0;
varying vec3 world_point;
float noise(vec3 p) {
	vec3 cell=floor(p),f=fract(p); f=f*f*(3.-2.*f);
	vec3 s=vec3(17.,59.,113.);
	float a=dot(cell,s);
	return mix(mix(mix(fract(sin(a)*43758.5453),fract(sin(a+17.)*43758.5453),f.x),mix(fract(sin(a+59.)*43758.5453),fract(sin(a+76.)*43758.5453),f.x),f.y),mix(mix(fract(sin(a+113.)*43758.5453),fract(sin(a+130.)*43758.5453),f.x),mix(fract(sin(a+172.)*43758.5453),fract(sin(a+189.)*43758.5453),f.x),f.y),f.z);
}
float height_at(vec2 uv) { return dot(texture(surface_albedo,uv).rgb,vec3(.299,.587,.114)); }
void vertex() { world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
	if (occlusion_hidden(world_point, FRAGCOORD.xy, INV_VIEW_MATRIX[3].xyz)) discard;
	float broad=noise(world_point*2.2);
	float grain=noise(world_point*24.);
	vec3 color=tint.rgb*(.85+broad*.20+grain*.07);
	if (organic_kind==1) {
		float bark=sin(world_point.x*32.+world_point.z*27.+noise(world_point*vec3(5.,.6,5.))*9.);
		color*=.85+smoothstep(-.6,.6,bark)*.25;
	} else if (organic_kind==2) {
		float vein=1.-smoothstep(.008,.035,abs(UV.x-.5));
		color*=.86+UV.y*.18+vein*.18;
	}
	if (textured) {
		color*=texture(surface_albedo,UV).rgb;
		vec2 pixel=1./vec2(textureSize(surface_albedo,0));
		float x=height_at(UV-vec2(pixel.x,0))-height_at(UV+vec2(pixel.x,0));
		float y=height_at(UV-vec2(0,pixel.y))-height_at(UV+vec2(0,pixel.y));
		NORMAL_MAP=normalize(vec3(x*relief_strength,y*relief_strength,1.))*.5+.5;
	}
	float oxidation=patina*smoothstep(.47,.77,broad);
	ALBEDO=mix(color,vec3(.07,.18,.15),oxidation);
	ROUGHNESS=clamp(material_roughness+(grain-.5)*.12+oxidation*.3,.22,.98);
	METALLIC=material_metallic*(1.-oxidation);
	SPECULAR=.35;
}
