shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float phase=0.;
uniform float accord=0.;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	float ripple=sin(local.x*.47+local.z*.23+phase*.17)*.25+sin(local.z*.38-phase*.13)*.23;
	float y=local.y+5.+ripple;
	float layer=exp(-abs(y)*.26);
	float band=1.-smoothstep(-1.,10.,y);
	float edge=1.-smoothstep(9.,12.,abs(local.y));
	vec3 blue=mix(vec3(.053,.103,.18),vec3(.20,.30,.43),layer);
	ALBEDO=mix(blue,vec3(.49,.37,.24),accord*.30*layer);
	ALPHA=(.41*layer+.29*band)*edge;
}
