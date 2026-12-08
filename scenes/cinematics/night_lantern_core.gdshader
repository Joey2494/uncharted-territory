shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform float shot_time = 0.0;
uniform float power = 1.0;

void fragment() {
	vec2 flow = vec2(UV.x * 6.0, UV.y * 3.6 + shot_time * 1.88);
	flow.x += cloud_noise(flow * 0.55) * 0.48;
	float fire = smoothstep(0.29, 0.79, cloud_field(flow));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 amber = mix(vec3(0.67, 0.14, 0.014), vec3(1.0, 0.63, 0.16), fire);
	amber = mix(amber, vec3(1.0, 0.85, 0.55), fire * (1.0 - rim * 0.52));
	ALBEDO = amber * mix(0.09, 1.48, clamp(power, 0.0, 1.0));
	EMISSION = amber * (0.60 + fire * 1.27) * power;
}
