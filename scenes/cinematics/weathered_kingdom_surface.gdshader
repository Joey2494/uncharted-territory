shader_type spatial;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.26, 0.25, 0.23, 1.0);
uniform float course_height = 0.56;
uniform float weathering = 0.72;
uniform float metal_content = 0.0;
uniform float chipped_crown = 0.0;

varying vec3 stone_position;
varying vec3 stone_normal;
varying vec3 model_position;

void vertex() {
	model_position = VERTEX;
	stone_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stone_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float blockwork(vec2 p, float scale) {
	vec2 grid = p / vec2(scale * 2.08, scale);
	float row = floor(grid.y);
	grid.x += (mod(row, 2.0) * 0.46) + (cloud_hash(vec2(row, 11.0)) - 0.5) * 0.18;
	vec2 block = floor(grid);
	vec2 cell = fract(grid);
	vec2 edge = min(cell, 1.0 - cell);
	float seam = min(edge.x * 1.42, edge.y);
	float aa = clamp(fwidth(seam), 0.002, 0.10);
	float mortar = 1.0 - smoothstep(0.015 - aa, 0.037 + aa, seam);
	float rim = smoothstep(0.032, 0.058, cell.y) - smoothstep(0.063, 0.102, cell.y);
	return 0.81 + cloud_hash(block + vec2(17.0, 2.0)) * 0.25 + rim * 0.11 - mortar * 0.35;
}

void fragment() {
	if (chipped_crown > 0.5 && model_position.x > -0.045 &&
			model_position.y > 1.73 + model_position.x * 0.65 - model_position.z * 0.33) {
		discard;
	}
	vec3 p = stone_position;
	vec3 n = normalize(stone_normal);
	vec2 face = vec2(p.x + p.z * 0.83, p.y);
	float damp = cloud_field(face * vec2(0.72, 0.63) + vec2(11.78, 3.11));
	float rain = cloud_field(face * vec2(2.9, 0.26));
	float stain = smoothstep(0.47, 0.79, damp * 0.45 + rain * 0.62);
	float mottling = cloud_field(vec2(p.x + p.z * 0.53, p.y + p.z * 0.37) * 3.7);
	float grain = cloud_noise(p.xz * 19.0 + p.y * vec2(7.3, 15.1));
	vec3 color = stone_color.rgb * (0.77 + mottling * 0.37 + grain * 0.13);
	if (metal_content > 0.0) {
		float oxide = smoothstep(0.40, 0.78, damp * 0.53 + mottling * 0.53);
		color = mix(color, vec3(0.045, 0.035, 0.020), oxide * 0.73);
		color = mix(color, vec3(0.057, 0.071, 0.036), smoothstep(0.63, 0.82, damp) * 0.28);
		METALLIC = metal_content * (1.0 - oxide * 0.65);
		ROUGHNESS = 0.47 + oxide * 0.39;
	} else {
		float vertical = 1.0 - smoothstep(0.22, 0.68, abs(n.y));
		float courses = 1.0;
		if (course_height > 0.0) {
			float from_x = blockwork(p.xy, course_height);
			float from_z = blockwork(p.zy, course_height);
			courses = mix(1.0, mix(from_x, from_z, abs(n.x) / max(abs(n.x) + abs(n.z), 0.01)), vertical);
		}
		float moss = smoothstep(0.60, 0.81, damp * 0.69 + mottling * 0.32 + n.y * 0.07);
		color *= courses * (1.0 - weathering * stain * (0.37 + vertical * 0.22));
		color = mix(color, vec3(0.043, 0.059, 0.025), moss * weathering * 0.68);
		ROUGHNESS = 0.88 - stain * weathering * 0.19;
	}
	ALBEDO = color;
}
