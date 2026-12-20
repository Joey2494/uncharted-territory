shader_type spatial;
render_mode unshaded;
uniform bool great_dial = false;
varying vec2 depth_position;
void vertex() { depth_position = VERTEX.xz; }
void fragment() {
	float radius = length(depth_position);
	float shelves = pow(max(0.0,sin(radius*0.9)),10.0);
	float haze = exp(-radius*0.045);
	ALBEDO = mix(vec3(0.012,0.022,0.030),vec3(0.027,0.055,0.071),haze);
	ALBEDO += vec3(0.008,0.016,0.020)*shelves*haze;
	if (great_dial) {
		float angle = atan(depth_position.y,depth_position.x+0.00001);
		float aa = max(0.022,fwidth(radius));
		float hour = abs(fract(angle*1.909859+0.5)-0.5);
		float minute = abs(fract(angle*22.918312+0.5)-0.5);
		float mark = 1.0-smoothstep(0.035,0.11,minute);
		float hand = (1.0-smoothstep(0.012,0.022,hour))*smoothstep(1.12,1.3,radius);
		float groove = abs(fract(radius*0.48)-0.5);
		float wedge = abs(fract(angle*3.819719+0.25)-0.5);
		float cut = smoothstep(0.0,aa,wedge*radius*0.26);
		float grit = fract(sin(dot(floor(depth_position*17.0),vec2(15.71,41.23)))*4375.3);
		float stone = 0.53+0.14*cos(angle*12.0)+0.12*sin(radius*1.88)+0.15*grit;
		vec3 slate = mix(vec3(0.069,0.107,0.15),vec3(0.245,0.316,0.377),stone);
		slate *= mix(0.58,1.0,cut);
		slate *= 1.0-0.48*smoothstep(7.92,8.42,radius);
		slate *= 0.86+0.14*smoothstep(0.0,0.04,groove);
		float arc = 1.0-smoothstep(0.017,0.017+aa,abs(abs(radius-5.63)-0.47));
		float scale = mark*smoothstep(7.22,7.45,radius)*(1.0-smoothstep(7.7,7.77,radius));
		ALBEDO = mix(slate,vec3(0.62,0.46,0.26),max(hand*0.59,arc));
		ALBEDO += vec3(0.22,0.44,0.65)*scale;
		// Project the style onto the engraved face, entirely beneath the bridge.
		vec2 p = inverse(mat2(vec2(3.24,3.70),vec2(-0.92,6.72))) * depth_position;
		float shadow = min(min(p.x,p.y),1.0-p.x-p.y);
		ALBEDO *= 1.0-0.54*smoothstep(-0.018,0.018,shadow);
	}
}
