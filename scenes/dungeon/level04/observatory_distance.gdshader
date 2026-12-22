shader_type sky;
// Infinitely distant architecture and haze. No scene meshes or screen overlay.
float sky_hash(vec2 p) { return fract(sin(dot(p,vec2(53.7,179.1)))*4375.83); }
void sky() {
	vec3 direction = normalize(EYEDIR);
	float azimuth = atan(direction.x,direction.z);
	float height = direction.y;
	float bay = fract(azimuth*5.09296+0.5);
	float rib = 1.0-smoothstep(0.018,0.055,min(bay,1.0-bay));
	float arch_curve = sqrt(max(0.0,1.0-pow(abs(bay-0.5)*2.0,2.0)));
	float vault = 1.0-smoothstep(0.006,0.028,abs(height-(arch_curve*0.22-0.08)));
	float terrace = (1.0-smoothstep(0.007,0.024,abs(height+0.32)))+(1.0-smoothstep(0.006,0.018,abs(height+0.61)))*0.5;
	float mist = exp(-pow(abs(height+0.38)*2.7,2.0));
	vec3 base = mix(vec3(0.012,0.022,0.032),vec3(0.027,0.050,0.066),mist);
	base *= 1.0-rib*0.25-vault*0.12;
	base += vec3(0.012,0.024,0.030)*terrace;
	float slits = (1.0-smoothstep(0.003,0.009,abs(bay-0.17)))*smoothstep(-0.75,-0.60,height)*(1.0-smoothstep(-0.45,-0.30,height));
	base += vec3(0.016,0.044,0.060)*slits;
	float aged = sky_hash(floor(vec2(azimuth*150.0,height*100.0)));
	// Lower galleries recede beneath the elevated walkways. Project the star
	// field onto a distant horizontal plane so it stays stable during pans.
	vec2 field = direction.xz/max(0.28,-height);
	float depth = length(field);
	float haze = 0.5+0.5*cos(depth*6.0+direction.x*3.0);
	base += mix(vec3(0.026,0.036,0.071),vec3(0.038,0.064,0.101),haze);
	float tier = fract(depth*2.3);
	float pillars = smoothstep(0.42,0.49,abs(fract(azimuth*10.1859)-0.5));
	float ledge = smoothstep(0.91,0.96,tier);
	base += vec3(0.025,0.037,0.051)*(ledge+pillars*0.45)*smoothstep(0.22,0.64,depth);
	vec2 cell = field*24.0;
	vec2 id = floor(cell);
	float seed = sky_hash(id);
	vec2 delta = fract(cell)-0.18-vec2(sky_hash(id+3.7),sky_hash(id+8.5))*0.64;
	float star = exp(-dot(delta,delta)*360.0)*smoothstep(0.87,1.0,seed);
	base += vec3(0.27,0.42,0.62)*star;
	COLOR = base*(0.97+aged*0.06);
}
