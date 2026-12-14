shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float morph : hint_range(0.0, 1.0) = 0.0;
uniform float effect_time = 0.0;
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform int march_steps : hint_range(16, 52) = 52;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

float fire_noise(vec2 p) {
	return noise(p) * 0.57 + noise(p * 2.13 + 7.4) * 0.28 + noise(p * 4.37 - 4.6) * 0.15;
}

float ellipsoid(vec3 p, vec3 radius) {
	float k0 = length(p / radius);
	float k1 = length(p / (radius * radius));
	return k0 * (k0 - 1.0) / max(k1, 0.001);
}

float box_distance(vec3 p, vec3 extent) {
	vec3 q = abs(p) - extent;
	return length(max(q, vec3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0);
}

float smooth_union(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float skull(vec3 p) {
	float head = ellipsoid(p - vec3(0.0, 0.12, -0.025), vec3(0.247, 0.295, 0.22));
	head = max(head, abs(p.x) - (0.218 + 0.036 * clamp((p.y + 0.04) / 0.3, 0.0, 1.0)));
	float upper_jaw = ellipsoid(p - vec3(0.0, -0.105, 0.075), vec3(0.16, 0.12, 0.145));
	head = smooth_union(head, upper_jaw, 0.035);
	vec3 mirror = vec3(abs(p.x), p.y, p.z);
	vec3 cheek_position = mirror - vec3(0.18, -0.07, 0.095);
	cheek_position.y += (mirror.x - 0.18) * 0.45;
	float cheek = ellipsoid(cheek_position, vec3(0.076, 0.042, 0.085));
	head = smooth_union(head, cheek, 0.018);
	float jaw = ellipsoid(p - vec3(0.0, -0.325, 0.025), vec3(0.132, 0.034, 0.10));
	float hinge = ellipsoid(mirror - vec3(0.145, -0.215, -0.025), vec3(0.029, 0.13, 0.055));
	head = min(head, smooth_union(jaw, hinge, 0.015));
	vec3 brow_position = mirror - vec3(0.115, 0.12, 0.145);
	brow_position.y -= (mirror.x - 0.115) * 0.65;
	float brow = box_distance(brow_position, vec3(0.097, 0.026, 0.065)) - 0.01;
	head = smooth_union(head, brow, 0.018);
	vec3 eye_position = mirror - vec3(0.12, 0.055, 0.205);
	eye_position.y -= (mirror.x - 0.12) * 0.65;
	float eyes = ellipsoid(eye_position, vec3(0.098, 0.065, 0.165));
	head = max(head, -eyes);
	float nose = max(abs(p.x) - clamp((0.005 - p.y) * 0.32, 0.008, 0.043), max(abs(p.y + 0.075) - 0.07, abs(p.z - 0.175) - 0.11));
	head = max(head, -nose);
	float hollow = ellipsoid(mirror - vec3(0.178, -0.145, 0.17), vec3(0.063, 0.062, 0.105));
	head = max(head, -hollow);
	float mouth = box_distance(p - vec3(0.0, -0.235, 0.145), vec3(0.126, 0.061, 0.135));
	head = max(head, -mouth);
	float tooth_x = mod(p.x + 0.135, 0.045) - 0.0225;
	float tooth_length = mix(0.055, 0.092, step(0.085, abs(p.x)));
	float tooth_tip = -0.165 - tooth_length;
	float tooth_width = 0.017 * clamp((p.y - tooth_tip) / tooth_length, 0.06, 1.0);
	float teeth = box_distance(vec3(tooth_x, p.y + 0.165 + tooth_length * 0.5, p.z - 0.145), vec3(tooth_width, tooth_length * 0.5, 0.029));
	teeth = max(teeth, abs(p.x) - 0.134);
	float lower_width = 0.013 * clamp((-0.266 - p.y) / 0.048, 0.05, 1.0);
	float lower_teeth = box_distance(vec3(tooth_x, p.y + 0.294, p.z - 0.12), vec3(lower_width, 0.025, 0.025));
	lower_teeth = max(lower_teeth, abs(p.x) - 0.12);
	return min(head, min(teeth, lower_teeth));
}

float shape(vec3 p) {
	vec3 q = p;
	float flutter = sin(q.y * 27.0 - effect_time * 17.0 + sin(q.x * 20.0)) * sin(q.x * 24.0 + effect_time * 9.0);
	q += vec3(flutter, sin(q.z * 23.0 + effect_time * 13.0), flutter) * 0.004;
	return mix(length(q) - 0.255, skull(q), morph);
}

void fragment() {
	vec2 uv = (UV - 0.5) * vec2(1.12, 1.28);
	uv.y = -uv.y;
	uv /= 1.0 + burst * 0.45;
	float flow = fire_noise(vec2(uv.x * 13.0, uv.y * 10.0 - effect_time * 5.5));
	vec3 ray = vec3(uv, 0.7);
	float travel = 0.0;
	float closest = 1.0;
	float hit = 0.0;
	for (int i = 0; i < 52; i++) {
		if (i >= march_steps) { break; }
		vec3 p = ray - vec3(0.0, 0.0, travel);
		float distance_to_shape = shape(p);
		closest = min(closest, distance_to_shape);
		if (distance_to_shape < 0.0018) { hit = 1.0; break; }
		travel += max(0.002, distance_to_shape * 0.8);
		if (travel > 1.3) { break; }
	}
	float heat = max(0.0, 0.045 + flow * 0.14 - closest);
	float fringe = smoothstep(0.0, 0.12, heat) * (0.22 + flow * 0.63);
	float plume = fire_noise(vec2(uv.x * 18.0 + sin(effect_time * 2.0), uv.y * 8.0 - effect_time * 7.0));
	float flame = max(fringe, (1.0 - smoothstep(0.0, 0.02, closest - plume * 0.07)) * 0.25);
	vec3 result = mix(vec3(0.055, 0.003, 0.16), vec3(0.27, 0.018, 0.56), flow) * (0.65 + fringe * 0.45);
	float alpha = flame;
	if (hit > 0.5) {
		vec3 p = ray - vec3(0.0, 0.0, travel);
		vec2 e = vec2(0.0025, 0.0);
		vec3 normal = normalize(vec3(shape(p + e.xyy) - shape(p - e.xyy), shape(p + e.yxy) - shape(p - e.yxy), shape(p + e.yyx) - shape(p - e.yyx)));
		float lighting = 0.2 + 0.8 * max(0.0, dot(normal, normalize(vec3(-0.45, 0.65, 1.0))));
		float rim = pow(1.0 - max(0.0, normal.z), 2.0);
		vec3 bone = mix(vec3(0.018, 0.004, 0.045), vec3(0.20, 0.045, 0.32), lighting);
		float cavity = (1.0 - smoothstep(0.045, 0.17, p.z)) * morph;
		bone = mix(bone, vec3(0.009, 0.002, 0.021), cavity * 0.96);
		float scar_axis = p.x + 0.035 + p.y * 0.12 + sin(p.y * 51.0) * 0.009;
		float scar = (1.0 - smoothstep(0.002, 0.006, abs(scar_axis))) * smoothstep(0.10, 0.16, p.y);
		bone = mix(bone, vec3(0.008, 0.001, 0.02), scar * 0.85);
		vec2 eye_distance = vec2((abs(p.x) - 0.12) / 0.031, (p.y - 0.055 - (abs(p.x) - 0.12) * 0.65) / 0.014);
		float eye = exp(-dot(eye_distance, eye_distance) * 1.6) * (1.0 - smoothstep(0.055, 0.17, p.z)) * morph;
		bone += vec3(0.36, 0.015, 0.78) * eye * 0.95;
		vec3 orb = mix(vec3(0.055, 0.004, 0.16), vec3(0.27, 0.033, 0.50), pow(max(0.0, normal.z), 3.0) * (0.35 + flow * 0.65));
		result = mix(orb, bone, morph) + vec3(0.14, 0.005, 0.44) * rim * 0.75;
		result += vec3(0.10, 0.008, 0.25) * smoothstep(0.55, 0.87, flow) * (1.0 - cavity);
		alpha = 0.97;
	}
	float dissolve = smoothstep(burst * 1.15 - 0.08, burst * 1.15 + 0.12, flow);
	alpha *= mix(1.0, dissolve, step(0.001, burst)) * (1.0 - burst);
	ALBEDO = result;
	EMISSION = result * (0.08 + fringe * 0.20);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
