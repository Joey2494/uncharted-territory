shader_type spatial;

uniform vec4 stone : source_color = vec4(0.27, 0.28, 0.29, 1.0);
uniform float blockwork : hint_range(0.0,1.0) = 1.0;
varying vec3 at;
varying vec3 facing;

float grain(vec3 p) {
	return fract(sin(dot(p, vec3(17.13, 67.71, 32.84))) * 4553.51);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	bool floor_face = abs(facing.y) > 0.65;
	vec2 brick = floor_face ? at.xz * 0.62 : vec2(abs(facing.x) > 0.5 ? at.z : at.x, at.y * 3.0);
	brick.x += mod(floor(brick.y), 2.0) * 0.5;
	vec2 cell = fract(brick);
	vec2 edge = min(cell, 1.0 - cell);
	float grout = smoothstep(0.010, 0.034 + length(fwidth(brick)) * 0.35, min(edge.x, edge.y));
	float mottling = sin(at.x * 2.7 + sin(at.z * 2.2 + at.y * 2.0)) * 0.045;
	float shade = 0.91 + grain(vec3(floor(brick), 0.5)) * 0.18 + mottling;
	// Mineral streaks and damp lower masonry break up intact dark stone.
	float seep = smoothstep(0.38, 0.8, sin(at.x*1.7+sin(at.z*1.4))*0.5+0.5);
	seep *= 1.0-smoothstep(0.1,2.8,at.y);
	float fissure = 1.0-smoothstep(0.012,0.026,abs(sin(at.x*2.3+at.z*.8+sin(at.z*3.1)*.2)));
	ALBEDO = stone.rgb * mix(shade, mix(0.38, shade, grout), blockwork) * (1.0-seep*.19-fissure*.16);
	ROUGHNESS = mix(0.91,0.64,seep);
}
