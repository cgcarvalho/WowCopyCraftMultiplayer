// Same per-instance layout on every arena surface, including glowing crystals.
instance uniform vec3 occlusion_eye = vec3(0.);
instance uniform vec3 occlusion_target = vec3(0.);
instance uniform float occlusion_strength = 0.;
instance uniform float occlusion_height = .5;

float sight_distance(vec3 point, vec3 target) {
	vec3 ray = occlusion_eye - target;
	float along = dot(point - target, ray) / max(dot(ray, ray), .001);
	return along > .015 && along < .985 ? length(point - target - ray * along) / max(.08, 1. - along) : 100.;
}

bool occlusion_hidden(vec3 point, vec2 pixel, vec3 view_eye) {
	// The shadow pass uses the light's view: preserve the original shadow.
	if (occlusion_strength <= .001 || distance(view_eye, occlusion_eye) >= .1 || point.y <= .38) return false;
	float obstruction = min(sight_distance(point, occlusion_target), min(
		sight_distance(point, occlusion_target + vec3(0., occlusion_height, 0.)),
		sight_distance(point, occlusion_target - vec3(0., occlusion_height, 0.))));
	float cutaway = (1. - smoothstep(.28, .48, obstruction)) * occlusion_strength;
	if (cutaway <= .001) return false;
	const float bayer[16] = {0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.};
	int cell = int(mod(pixel.y, 4.)) * 4 + int(mod(pixel.x, 4.));
	return (bayer[cell] + .5) / 16. < cutaway * .92;
}
