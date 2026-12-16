shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock = 0.0;
uniform float radius = 2.35;
uniform float flood_radius = 6.45;
uniform vec3 lamps[3];
uniform bool flood = false;
uniform bool pools = false;
varying vec2 local;

void vertex(){
	local = VERTEX.xz;
}

void fragment(){
	vec2 p = local;
	float r = length(p);
	float a = atan(p.y, p.x + 0.0001);
	float seam = abs(sin(3.0*a+0.4*sin(r*2.0)))*r;
	float grains = sin(p.x * 1.9 + sin(p.y*2.4) + r * 4.2);
	float band = smoothstep(0.962,1.,sin(r*2.7 + 0.57*grains + a*3.0));
	vec3 color = vec3(0.008,0.018,0.046) + vec3(0.007,0.022,0.05)*(0.7 + 0.25*grains + band);
	color += vec3(0.014,0.05,0.07) * (1.0-smoothstep(0.0,0.06,seam));
	float tide = flood ? flood_radius - length(p-vec2(0.,1.)) : -10.0;
	float shelter = -10.0;
	for(int i=0; i<3; i++){
		float d = radius - distance(p, lamps[i].xy);
		if(lamps[i].z > 0.5){ shelter = max(shelter,d); }
		else if (pools){ tide = max(tide,d); }
	}
	if(tide>=0.0){
		float current = 5.0*p.x + 2.2*sin(1.9*p.y+clock*2.2)+sin(3.*p.y-clock*1.9)+clock*2.8;
		float lace = smoothstep(0.55,1.,cos(current+sin(current*1.9)));
		color = mix(vec3(0.009,0.002,0.033),vec3(0.086,0.024,0.163),lace);
		color += vec3(0.28,0.083,0.44)*(1.-smoothstep(0.,0.19,tide));
	}
	if(shelter>=0.0){
		color = mix(vec3(0.039,0.074,0.096),vec3(0.29,0.16,0.055),shelter/radius);
		color += vec3(0.68,0.44,0.2)*(1.-smoothstep(0.,0.055,shelter));
	}
	ALBEDO = color;
}
