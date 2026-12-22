shader_type spatial;

uniform vec4 stone : source_color = vec4(0.27, 0.28, 0.29, 1.0);
uniform float blockwork : hint_range(0.0,1.0) = 1.0;
varying vec3 at;
varying vec3 facing;

float grain(vec3 p) {
	return fract(sin(dot(p, vec3(17.13, 67.71, 32.84))) * 4553.51);
}

float mineral(vec2 p){
	vec2 uv=fract(p);
	uv=uv*uv*(3.0-2.0*uv);
	vec3 cell=vec3(floor(p),0.3);
	return mix(mix(grain(cell),grain(cell+vec3(1,0,0)),uv.x),
		mix(grain(cell+vec3(0,1,0)),grain(cell+vec3(1,1,0)),uv.x),uv.y);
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
	vec2 plane = floor_face ? at.xz : vec2(abs(facing.x)>0.5 ? at.z : at.x,at.y);
	float cloud = mineral(plane*0.53);
	float grit = mineral(plane*15.8+cloud);
	float veins = mineral(plane*vec2(1.2,3.5)+0.64*cloud+0.27*grit);
	float relief = min(edge.x,edge.y);
	float grout = smoothstep(0.002,0.013+length(fwidth(brick))*0.25,relief);
	float bevel = smoothstep(0.018,0.038,relief)-smoothstep(0.04,0.077,relief);
	float shade = 0.728+grain(vec3(floor(brick),0.5))*0.15+0.17*cloud+0.091*grit+0.085*veins;
	vec3 base = mix(stone.rgb,vec3(dot(stone.rgb,vec3(0.3,0.5,0.2))),0.30);
	base *= mix(1.0,0.55+0.45*grout+0.048*bevel,blockwork);
	if(floor_face && abs(at.y)<0.005){
		base=mix(base,vec3(0.295,0.305,0.322)*(0.54+0.46*grout),0.30);
		float aisle=abs(at.x);
		if(at.z < -83.0 && at.z > -101.0){
			float edge_distance=abs(aisle-2.74);
			base*=1.0-0.22*(1.0-smoothstep(0.22,0.28,edge_distance));
			float inlay=1.0-smoothstep(0.013,0.042,abs(edge_distance-0.205));
			base=mix(base,vec3(0.435,0.362,0.25),inlay*0.70);
			for(int i=0;i<3;i++){
				vec2 foot=i==0 ? vec2(-8.5,-93.05) : (i==1 ? vec2(9.1,-94.3) : vec2(-10.75,-98.25));
				base*=mix(0.46,1.0,smoothstep(0.62,1.65,distance(at.xz,foot)));
			}
		}
		if(at.z>4.0 && at.z<19.0 && aisle<8.0){
			vec2 q=at.xz-vec2(0,11.5);
			float r=length(q);
			float angle=atan(q.y,q.x+0.0001);
			float ring=1.0-smoothstep(0.021,0.055,abs(abs(r-3.13)-0.17));
			float ray=1.0-smoothstep(0.02,0.055,abs(r-2.42-0.41*pow(abs(cos(angle*4.0)),4.0)));
			base=mix(base,vec3(0.41,0.345,0.24),max(ring,ray*0.58)*0.74);
		}
	}
	ALBEDO=base*shade;
	ROUGHNESS=0.86+0.12*grit;
	SPECULAR=0.13;
}
