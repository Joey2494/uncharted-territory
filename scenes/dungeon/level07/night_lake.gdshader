shader_type spatial;
render_mode cull_disabled;
varying vec3 at;
void vertex() {
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=sin(at.x*.18+at.z*.12+TIME*.19)*.025;
}
void fragment() {
	float a=sin(at.x*.34+sin(at.z*.17+TIME*.12)*1.8+TIME*.10);
	float b=sin(at.z*.27+sin(at.x*.13-TIME*.09)*1.5);
	float glint=pow(clamp(a*b,0.,1.),16.);
	float fresnel=pow(1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),3.);
	ALBEDO=mix(vec3(.015,.030,.048),vec3(.045,.072,.097),fresnel)+glint*.012;
	METALLIC=.32;
	ROUGHNESS=.30;
	SPECULAR=.42;
	EMISSION=vec3(.008,.016,.026)+vec3(.022,.043,.052)*glint;
	NORMAL_MAP=vec3(.5+a*.035,.5+b*.035,1.);
	NORMAL_MAP_DEPTH=.24;
}
