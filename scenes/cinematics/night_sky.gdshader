shader_type sky;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform float shot_time = 0.0;
uniform float darkness = 0.0;
uniform float lantern = 1.0;
uniform float daylight = 0.0;

void sky() {
	vec3 direction = normalize(EYEDIR);
	float elevation = direction.y;
	vec2 clouds_uv = direction.xz / (0.23 + abs(elevation + 0.07));
	clouds_uv *= vec2(2.5, 2.1);
	clouds_uv -= vec2(0.070, 0.028) * shot_time;
	float clouds = cloud_field(clouds_uv);
	float banks = smoothstep(0.24, 0.73, clouds);
	float horizon = exp(-abs(elevation + 0.10) * 3.9);
	vec3 horizon_color = mix(vec3(0.20, 0.225, 0.26), vec3(0.041, 0.051, 0.068), darkness);
	vec3 upper_color = mix(vec3(0.066, 0.082, 0.106), vec3(0.009, 0.014, 0.026), darkness);
	vec3 air = mix(upper_color, horizon_color, horizon);
	air += vec3(0.16, 0.19, 0.21) * daylight * (0.45 + horizon * 0.55);
	vec3 edge = vec3(0.20, 0.125, 0.069) * lantern * horizon;
	edge *= exp(-pow((direction.x + 0.17) * 2.4, 2.0)) * smoothstep(0.18, 0.67, clouds);
	COLOR = air * (0.62 + 0.57 * banks) + edge;
}
