shader_type spatial;
render_mode specular_disabled;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 origin;
uniform vec2 half_size;
uniform float seal_radius;
uniform float axis_width;
varying vec2 point;

void vertex(){
	point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz - origin;
}

float stroke(float d, float width, float aa){
	return 1.0-smoothstep(width, width+aa,abs(d));
}

void fragment(){
	vec2 p = point;
	vec2 edge = half_size-abs(p);
	float margin = min(edge.x,edge.y);
	float aa = max(0.009, length(fwidth(p))*0.46);
	float n = texture(grain,p*0.117).r;
	float chips = texture(grain,p*0.71).r;
	float wear = smoothstep(0.16,0.64,chips*0.64+n*0.36);
	vec3 stone = mix(vec3(0.156,0.172,0.201),vec3(0.32,0.314,0.3),n);
	stone *= 0.85+0.22*chips;
	vec3 slate = stone*vec3(0.57,0.63,0.71);
	vec3 bronze = mix(vec3(0.204,0.169,0.11),vec3(0.425,0.319,0.174),wear);
	float border = abs(margin-0.94);
	float band = 1.0-smoothstep(0.19,0.21,border);
	float fillet = stroke(border-0.145,0.017,aa);
	float axis = abs((half_size.x>half_size.y && seal_radius==0.0 ? p.y : p.x));
	float lane = abs(axis-axis_width);
	if(axis_width>0.0){
		band = max(band,1.0-smoothstep(0.09,0.12,lane));
		fillet = max(fillet,stroke(lane,0.016,aa));
	}
	vec3 col = mix(stone,slate,band);
	col = mix(col,bronze,fillet*(0.32+0.5*wear));
	if(seal_radius>0.0){
		float r = length(p)/seal_radius;
		float angle = atan(p.y,p.x+0.00001);
		float oct = cos(mod(angle+0.392699,0.785398)-0.392699)*r;
		float ring = stroke(oct-0.89,0.087,aa/seal_radius);
		float disk = 1.0-smoothstep(0.77,0.8,oct);
		float petals = 0.32+0.38*pow(abs(cos(angle*4.0)),5.0);
		if(seal_radius>4.0){
			petals = 0.39+0.31*pow(abs(cos(angle*8.0)),3.0);
			ring=max(ring,stroke(oct-0.74,0.013,aa/seal_radius));
		} else if(seal_radius<2.5){
			petals = 0.28+0.42*pow(abs(cos(angle*2.0)),4.0);
		}
		float rays = (1.0-smoothstep(petals,petals+0.015,r))*smoothstep(0.21,0.23,r);
		float lines = max(stroke(abs(oct-0.89)-0.061,0.007,aa/seal_radius),stroke(r-0.21,0.01,aa/seal_radius));
		float jewel = stroke(abs(p.x)+abs(p.y)-seal_radius*0.135,0.032,aa);
		float ticks = stroke(sin(angle*16.0)*r,0.085,aa)*stroke(oct-0.89,0.025,aa/seal_radius);
		col = mix(col,stone,disk);
		col = mix(col,slate,max(ring,disk*0.55));
		col = mix(col,stone*vec3(1.22,1.08,0.86),rays*0.78);
		col = mix(col,bronze,max(max(lines,ticks),jewel)*(0.25+0.63*wear));
	}
	ALBEDO = col * (0.89+0.11*smoothstep(0.08,0.72,n)) * mix(0.57,1.0,smoothstep(0.0,1.7,margin));
	ROUGHNESS = 0.94;
}
