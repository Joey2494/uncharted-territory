shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform bool halo = false;
uniform float strength = 1.0;
uniform float reach = 1.0;
uniform float shot_time = 0.0;

void fragment() {
	float opacity;
	if (halo) {
		float radius = length(UV - vec2(0.5)) * 2.0;
		opacity = exp(-radius * 4.9) * (1.0 - smoothstep(0.45, 1.0, radius)) * 0.84;
	} else {
		float width = 0.13 + 0.72 * UV.y;
		float edge = 1.0 - smoothstep(0.06, width, abs(UV.x - 0.5) * 2.0);
		float end = 1.0 - smoothstep(reach * 0.47, reach + 0.005, UV.y);
		float grain = cloud_noise(vec2(UV.x * 23.0 - shot_time * 0.29, UV.y * 2.8));
		opacity = edge * end * mix(0.12, 0.35, grain) * (1.0 - UV.y * 0.24);
	}
	ALBEDO = mix(vec3(1.0, 0.48, 0.14), vec3(1.0, 0.82, 0.50), halo ? 0.66 : 0.25);
	ALPHA = clamp(opacity * strength, 0.0, 1.0);
}
