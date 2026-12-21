shader_type sky;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform float shot_time = 0.0;

void sky() {
	vec3 ray = normalize(EYEDIR);
	float elevation = max(ray.y, 0.0);
	float horizon = exp(-elevation * 5.2);
	vec3 blue = mix(vec3(0.070, 0.255, 0.48), vec3(0.31, 0.49, 0.67), horizon);
	float azimuth = atan(ray.x, -ray.z);
	vec2 at = vec2(azimuth * 3.8, ray.y * 18.0 + 2.2) - vec2(0.035, 0.016) * shot_time;
	float moisture = cloud_field(at);
	float soft_cloud = smoothstep(0.53, 0.72, moisture) * smoothstep(-0.22, -0.045, ray.y);
	float bright_edge = smoothstep(0.52, 0.75, cloud_field(at - vec2(0.19, 0.14)));
	vec3 pale = mix(vec3(0.40, 0.51, 0.62), vec3(0.90, 0.85, 0.75), bright_edge);
	float ground_haze = 1.0 - smoothstep(-0.14, 0.045, ray.y);
	COLOR = mix(mix(blue, pale, soft_cloud * 0.83), vec3(0.38, 0.46, 0.53), ground_haze * 0.88);
}
