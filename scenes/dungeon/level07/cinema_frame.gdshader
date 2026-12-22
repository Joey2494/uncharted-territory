shader_type canvas_item;
uniform float title=0.;
uniform float amount=1.;
uniform vec2 daylight=vec2(-1.);
void fragment(){
	vec2 p=UV*2.-1.;
	float edge=smoothstep(.36,1.82,dot(p,p));
	float lower=smoothstep(.73,1.,UV.y);
	float sky=1.-smoothstep(.04,.41,UV.y);
	vec2 delta=(UV-daylight)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float open_sky=smoothstep(.035,.30,length(delta));
	sky*=open_sky;
	vec3 ink=mix(vec3(.023,.049,.099),vec3(.015,.023,.043),lower);
	COLOR=vec4(ink,amount*(.23*edge+.37*lower+.08*sky+title*.58*sky));
}
