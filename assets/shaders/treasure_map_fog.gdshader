shader_type canvas_item;
render_mode unshaded;

uniform vec2 centers[7];
uniform float revealed[7];
// Actual illustration bounds, including each building and its entrance label.
uniform vec4 clear_rects[7];
uniform float map_aspect = 1.5;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(
		mix(mix(hash3(cell), hash3(cell+vec3(1,0,0)), f.x),
			mix(hash3(cell+vec3(0,1,0)), hash3(cell+vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(cell+vec3(0,0,1)), hash3(cell+vec3(1,0,1)), f.x),
			mix(hash3(cell+vec3(0,1,1)), hash3(cell+vec3(1,1,1)), f.x), f.y), f.z);
}
float cloud_noise(vec3 p) {
	return noise3(p)*0.57 + noise3(p*2.03+vec3(13.2,8.7,2.1))*0.29
		+ noise3(p*4.11+vec3(5.1,17.3,11.4))*0.14;
}
float rounded_box(vec2 p, vec2 half_size) {
	float corner = 0.075;
	vec2 d = abs(p) - half_size + corner;
	return length(max(d,vec2(0.0))) + min(max(d.x,d.y),0.0) - corner;
}
void fragment() {
	vec2 aspect = vec2(map_aspect,1.0);
	vec2 pos = UV * aspect;
	float protection = 1.0;
	// Neighbouring clouds cannot spill across an already revealed landmark.
	for (int i=0; i<7; i++) {
		vec2 local = (UV-clear_rects[i].xy)*aspect;
		float sdf = rounded_box(local,clear_rects[i].zw*aspect);
		float rolling_edge = cloud_noise(vec3(UV*18.0+vec2(TIME*0.008,0.0),float(i)*1.7))-0.5;
		float clear_area = 1.0-smoothstep(-0.006,0.045,sdf+rolling_edge*0.035);
		protection *= 1.0-clear_area*smoothstep(0.12,0.94,revealed[i]);
	}
	float paper_edge = smoothstep(0.012,0.05,min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
	float transmittance = 1.0;
	vec3 scattered = vec3(0.0);
	// Short orthographic volume march. Density changes with depth rather than
	// painting one flat mask over the paper. Front-lit lobes overlap dark cores.
	if (protection*paper_edge > 0.001) {
		vec3 wind = vec3(TIME*0.022,-TIME*0.013,TIME*0.009);
		for (int step=0; step<8; step++) {
			float z = 1.0-float(step)*0.2857;
			float envelope = 0.0;
			vec2 dispersion = vec2(0.0);
			for (int i=0; i<7; i++) {
				float fade = revealed[i];
				vec2 direction = vec2(sin(float(i)*2.4+0.6),cos(float(i)*1.7));
				vec2 center = centers[i]*aspect + direction*fade*0.09;
				float spread = 0.265+fade*0.16;
				vec2 radial = (pos-center)/spread;
				float dome = 1.0-dot(radial,radial)-z*z*0.85;
				float body = smoothstep(-0.22,0.68,dome);
				float weight = body*pow(1.0-fade,1.65);
				envelope = max(envelope,weight);
				dispersion += direction*weight*fade*1.8;
			}
			vec3 p = vec3(pos*14.5+dispersion,z*1.8)+wind;
			// Multiple scales produce rounded puffs and smaller rolling wisps.
			float shape = cloud_noise(p);
			float density = smoothstep(0.23,0.79,shape)*envelope;
			float light_sample = noise3(p+vec3(-0.38,-0.48,0.45));
			float lighting = clamp(0.48+z*0.24+(shape-light_sample)*0.75,0.12,0.92);
			vec3 shade = mix(vec3(0.105,0.155,0.235),vec3(0.36,0.435,0.53),lighting);
			float opacity = 1.0-exp(-density*0.54);
			scattered += transmittance*opacity*shade;
			transmittance *= 1.0-opacity;
		}
	}
	float alpha = (1.0-transmittance)*protection*paper_edge*0.69;
	vec3 cloud_color = scattered/max(1.0-transmittance,0.0001);
	COLOR = vec4(cloud_color,alpha);
}
