shader_type sky;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform float shot_time = 0.0;
uniform float darkness = 0.0;
uniform float lantern = 1.0;
uniform float morning = 0.0;
uniform vec2 dawn_disc = vec2(-.295,.11);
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
	vec2 sky_pos=direction.xy;
	// Project the luminous disc onto the lens plane at the end of the pullback.
	vec2 centre=dawn_disc/sqrt(max(.001,1.-dot(dawn_disc,dawn_disc)));
	float sun=length(sky_pos/max(.01,-direction.z)-centre);
	vec3 dawn=mix(vec3(.96,.68,.45),vec3(.135,.245,.40),smoothstep(-.08,.34,elevation));
	dawn+=vec3(.54,.36,.21)*exp(-sun*6.)+vec3(1.,.87,.56)*(1.-smoothstep(.031,.036,sun));
	dawn+=vec3(.17,.14,.12)*(banks-.5);
	COLOR=mix(COLOR,dawn,morning);
}
