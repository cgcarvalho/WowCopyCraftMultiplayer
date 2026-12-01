shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float effect_time = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 i = floor(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void fragment() {
	float flow = noise(vec2(UV.x * 6.0, UV.y * 9.0 + effect_time * 8.0));
	float detail = noise(vec2(UV.x * 13.0 + effect_time, UV.y * 21.0 - effect_time * 5.0));
	float edge = abs(UV.x - 0.5) * 2.0;
	float flame = 1.0 - smoothstep(0.1, 1.0, edge + flow * 0.35 + detail * 0.2);
	float fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5);
	vec3 color = mix(vec3(0.06, 0.003, 0.18), vec3(0.25, 0.025, 0.46), flame * fade);
	vec2 embers = vec2(UV.x * 13.0, UV.y * 27.0 + effect_time * 11.0);
	float spark = step(0.965, hash(floor(embers))) * (1.0 - smoothstep(0.1, 0.3, abs(fract(embers.x) - 0.5)));
	color += vec3(0.20, 0.025, 0.35) * spark * fade;
	float alpha = clamp(flame * fade * opacity * 0.62, 0.0, 1.0);
	if (alpha < 0.003) { discard; }
	ALBEDO = color;
	EMISSION = color * 0.3 * alpha;
	ALPHA = alpha;
}
