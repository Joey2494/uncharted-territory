shader_type spatial;
#include "res://scenes/cinematics/night_cloud_field.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float steep = 1.0 - smoothstep(0.43, 0.88, abs(normalize(world_normal).y));
	float distant = smoothstep(47.0, 139.0, -world_pos.z);
	float soil = cloud_field(world_pos.xz * 0.12);
	float granite = cloud_field(vec2(world_pos.x + world_pos.z * 0.71, world_pos.y * 1.7) * 0.31);
	float strata = sin(world_pos.y * 1.38 + world_pos.x * 0.32 + granite * 3.5) * 0.5 + 0.5;
	float fracture = cloud_field(vec2(world_pos.x * 0.82 + world_pos.z * 0.62, world_pos.y * 0.27));
	float grain = cloud_field(vec2(world_pos.x + world_pos.z, world_pos.y) * 2.5);
	float dark_seam = smoothstep(0.22, 0.49, fracture);
	vec3 rock = mix(vec3(0.043, 0.050, 0.063), vec3(0.22, 0.23, 0.24),
		(granite * 0.57 + strata * 0.22 + grain * 0.21) * (0.60 + dark_seam * 0.40));
	vec3 grass = mix(vec3(0.050, 0.062, 0.031), vec3(0.18, 0.17, 0.089), soil);
	vec3 ink = mix(grass, rock, max(steep, distant * 0.84));
	float snow = smoothstep(53.0, 75.0, world_pos.y + soil * 13.0) * distant * (1.0 - steep * 0.81) * dark_seam;
	ALBEDO = mix(ink, vec3(0.35, 0.38, 0.40), snow);
	ROUGHNESS = 0.91;
}
