shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float left = 1. - smoothstep(.32, .86, UV.x);
	float edge = smoothstep(.20,.78,length((UV-vec2(.53,.48))*vec2(1.05,1.18)));
	float bottom = smoothstep(.68,1.,UV.y);
	vec3 tint = mix(vec3(.019,.035,.055),vec3(.032,.047,.061),UV.y);
	COLOR = vec4(tint,clamp(left*.70+edge*.38+bottom*.25,.04,.94));
}
