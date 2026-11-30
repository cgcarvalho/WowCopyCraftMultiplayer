shader_type spatial;
varying vec3 point;
void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(point.x * .35 + TIME * .8) * .10 + sin(point.z * .53 - TIME * 1.1) * .06;
}
void fragment() {
	float wave = sin(point.x * 1.4 + point.z * .8 + TIME * .9) * sin(point.z * 1.7 - TIME * .7);
	ALBEDO = mix(vec3(.014,.035,.05), vec3(.035,.08,.10), wave * .5 + .5);
	ROUGHNESS = .48;
	METALLIC = .05;
	NORMAL_MAP = normalize(vec3(.035 * cos(point.x * 2. + TIME), .035 * sin(point.z * 2. - TIME), 1.)) * .5 + .5;
}
