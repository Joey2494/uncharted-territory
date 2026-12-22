shader_type sky;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform float shot_time = 0.0;

void sky() {
	vec3 ray = normalize(EYEDIR);
	vec2 angles = vec2(atan(ray.x, -ray.z), ray.y);
	vec2 wind = vec2(0.021, 0.006) * shot_time;
	vec2 p = angles * vec2(9.4, 15.2) - wind;
	vec2 drift = vec2(cloud_field(p * 0.69), cloud_field(p * 0.71 + vec2(11.7, -19.2)));
	p += (drift - 0.5) * .84;
	float banks = cloud_field(p);
	float cut = smoothstep(0.22, 0.81, banks);
	float light_edge = smoothstep(-0.04, 0.18, banks - cloud_field(p + vec2(-0.32, 0.25)));
	float gold = exp(-pow((angles.x + 0.17) * 2.87, 2.0) - pow((angles.y - 0.06) * 6.1, 2.0));
	float horizon = exp(-abs(angles.y + 0.06) * 4.9);
	vec3 blue = mix(vec3(0.080, 0.132, 0.196), vec3(0.31, 0.30, 0.28), horizon);
	vec3 cloud = mix(vec3(0.17, 0.20, 0.28), vec3(0.48, 0.40, 0.34), light_edge);
	vec3 amber = vec3(0.41, 0.25, 0.11) * gold;
	COLOR = mix(blue + amber * 0.73, cloud + amber * (.42+.58*light_edge), cut);
}
