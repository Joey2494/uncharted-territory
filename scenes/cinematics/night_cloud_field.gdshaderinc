float cloud_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cloud_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 weight = fract(p);
	weight = weight * weight * (3.0 - 2.0 * weight);
	return mix(mix(cloud_hash(cell), cloud_hash(cell + vec2(1.0, 0.0)), weight.x),
		mix(cloud_hash(cell + vec2(0.0, 1.0)), cloud_hash(cell + 1.0), weight.x), weight.y);
}

float cloud_field(vec2 p) {
	return cloud_noise(p) * 0.57 + cloud_noise(p * 2.16) * 0.27
		+ cloud_noise(p * 4.61) * 0.11 + cloud_noise(p * 9.33) * 0.05;
}
