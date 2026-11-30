shader_type spatial;
uniform vec4 sand_color : source_color = vec4(.65,.45,.25,1.);
varying vec3 point;
float hash(vec2 value) { return fract(sin(dot(value,vec2(127.1,311.7)))*43758.5453); }
void vertex() { point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
	float grain=hash(floor(point.xz*55.));
	float broad=hash(floor(point.xz*1.7));
	float scuff=sin(length(point.xz)*23.+sin(point.x*3.)*.4);
	ALBEDO=sand_color.rgb*(.86+grain*.06+broad*.06+scuff*.02);
	ROUGHNESS=.98;
}
