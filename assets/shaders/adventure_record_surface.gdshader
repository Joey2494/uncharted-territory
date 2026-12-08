shader_type canvas_item;
render_mode unshaded;

// A single sheet, cut or cast from the material that the player is examining.
uniform int material_kind = 0;
uniform vec4 base : source_color = vec4(0.91, 0.84, 0.68, 1.0);
uniform vec4 patina : source_color = vec4(0.72, 0.57, 0.35, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x),
		mix(hash(i + vec2(0., 1.)), hash(i + vec2(1.)), f.x), f.y);
}

void fragment() {
	vec2 px = UV / max(fwidth(UV), vec2(0.00001));
	vec2 edge = min(UV, 1.0 - UV);
	float grain = hash(floor(px));
	float stain = noise2(UV * 6.0);
	float wear = 1.0 - smoothstep(0.0, 0.14, min(edge.x, edge.y) + stain * 0.024);
	float detail = 0.0;
	if (material_kind == 1) { // Weathered timber, grain follows the plank.
		float growth = px.y * 0.074 + 2.0 * sin(px.x * 0.009 + sin(px.y * 0.008));
		detail = pow(abs(sin(growth)), 8.0) * (0.15 + 0.20 * stain);
	} else if (material_kind == 2) { // Mineral flecks and shallow inclusions.
		detail = noise2(px * 0.14) * 0.26 + smoothstep(0.93, 1.0, grain) * 0.3;
	} else if (material_kind == 3) { // Brushed and oxidised copper.
		detail = noise2(vec2(px.x * 0.009, px.y)) * 0.21 + stain * stain * 0.34;
	} else if (material_kind == 4) { // A coated photographic glass plate.
		detail = smoothstep(0.025, 0.0 + 0.05, abs(UV.x - UV.y * 0.47 - 0.48)) * 0.08;
		detail += pow(stain, 3.0) * 0.24;
	} else { // Folded paper, fine fibres run across the sheet.
		float crease = abs(UV.x - 0.67 + noise2(UV * 20.) * 0.0018);
		detail = (1.0 - smoothstep(0.0005, 0.005, crease)) * 0.23;
		detail += noise2(vec2(px.x * 0.04, px.y * 0.7)) * 0.11;
	}
	COLOR = vec4(mix(base.rgb, patina.rgb, clamp(0.07 + detail + wear * 0.5 + grain * 0.09, 0.0, 0.95)), 1.0);
}
