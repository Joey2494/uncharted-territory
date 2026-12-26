shader_type spatial;
// Rough masonry and sand carry their detail in the albedo. Interpolate
// torch lighting over the relief mesh instead of relighting every grain.
render_mode vertex_lighting, diffuse_lambert, specular_disabled;
uniform vec3 ochre : source_color = vec3(0.84,0.65,0.43);
uniform bool dunes = false;
varying vec3 world;

uniform sampler2D lattice : repeat_enable, filter_linear;
float noise2(vec2 p){
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return texture(lattice,(floor(p)+f+0.5)/256.0).r;
}

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 p=world.xz;
	if(dunes){
		VERTEX.y+=.39*sin(p.x*.77+sin(p.y*.61))+.31*sin(p.y*.94+p.x*.3);
	}else{
		// Bury the outer edge of the sand banks under the slab bevels.
		VERTEX.y-=.021;
	}
}
void fragment(){
	vec2 p=world.xz;
	float bed=noise2(p*.32);
	float gust=noise2(p*.78+bed);
	float grains=noise2(p*22.);
	float phase=dot(p,vec2(.84,.44))+gust*.43+bed*.62;
	float ripple=sin(phase*21.+noise2(p*2.)*.65);
	float wind=smoothstep(.22,.8,gust)*(dunes?.052:.024);
	float shade=.84+.20*(bed-.5)+.13*(gust-.5)+.088*(grains-.5)+wind*ripple;
	shade-=.11*smoothstep(.82,.98,noise2(p*7.4));
	if(!dunes){
		// The recessed bed doubles as dark mortar between cut stones.
		shade*=mix(.57,1.,smoothstep(-.081,-.038,world.y));
	}
	EMISSION=dunes ? vec3(0.) : ochre*.12*(1.-smoothstep(-.08,-.04,world.y));
	ALBEDO=ochre*shade;
	ROUGHNESS=.99;
	SPECULAR=.08;
}