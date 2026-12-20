shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(.4,.35,.25,1);
uniform float kind = 0.0;
varying vec3 local;
float hash(vec3 p) { return fract(sin(dot(p,vec3(17.13,67.71,32.84)))*4553.51); }
float noise(vec3 p) {
	vec3 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() { local=VERTEX; }
void fragment() {
	float age=noise(local*5.0),grain=noise(local*140.0);
	float scratch=smoothstep(.94,.99,sin(local.y*156.0+noise(local*17.0)*6.0)*.5+.5);
	vec3 color=tint.rgb*(.87+age*.18+grain*.05);
	float rough=.86;
	if (kind>.5 && kind<1.5) {
		float patina=smoothstep(.30,.64,age);
		color=mix(color*.65,color,patina)+scratch*.025;
		rough=mix(.64,.39,patina); METALLIC=.82;
	} else if (kind>1.5 && kind<2.5) {
		float weave=sin(local.x*280.0)*sin(local.y*280.0);
		float brocade=pow(abs(sin((local.x+local.y)*18.0)*sin((local.x-local.y)*18.0)),10.0);
		color*=.92+weave*.025+brocade*.12; rough=.94;
	} else if (kind>2.5) {
		color*=.65+age*.35; rough=.27; METALLIC=.25;
	}
	ALBEDO=color; ROUGHNESS=rough;
	NORMAL_MAP=vec3(.5+(grain-.5)*.055,.5+(noise(local*140.0+7.0)-.5)*.055,1.0);
	NORMAL_MAP_DEPTH=.18;
}
