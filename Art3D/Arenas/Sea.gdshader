shader_type spatial;
varying vec3 point;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float swell(vec2 p) {
	return sin(p.x*.58+p.y*.32+TIME*.8)*.5+sin(p.y*.93-p.x*.18-TIME*.67)*.27+noise(p*1.4+TIME*.13)*.23;
}
void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += swell(point.xz)*.18;
}
void fragment() {
	vec2 p=point.xz;
	float wave=swell(p)*.5+.5;
	float detail=noise(p*3.8+vec2(TIME*.2,-TIME*.13));
	float edge_distance=length(max(abs(p)-vec2(11.7,8.7),vec2(0.)));
	float foam=(1.-smoothstep(.12,1.3,edge_distance))*smoothstep(.42,.75,detail+wave*.17);
	ALBEDO=mix(mix(vec3(.010,.030,.055),vec3(.025,.095,.13),wave),vec3(.17,.27,.29),foam*.7);
	ROUGHNESS=.52+detail*.12+foam*.13;
	SPECULAR=.25;
	METALLIC=.05;
	float dx=swell(p+vec2(.04,0))-swell(p-vec2(.04,0));
	float dz=swell(p+vec2(0,.04))-swell(p-vec2(0,.04));
	NORMAL_MAP=normalize(vec3(-dx*.7,-dz*.7,1.))*.5+.5;
}
