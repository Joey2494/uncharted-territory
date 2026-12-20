shader_type canvas_item;
uniform float sunlight;
varying float opacity;
void vertex(){opacity=COLOR.a;}
void fragment(){
	vec2 step_uv=max(fwidth(UV)*.85,TEXTURE_PIXEL_SIZE);
	vec4 glyph=texture(TEXTURE,UV);
	float hi=texture(TEXTURE,UV+step_uv).a;
	float lo=texture(TEXTURE,UV-step_uv).a;
	float rim=max(max(hi,lo),max(texture(TEXTURE,UV+vec2(step_uv.x,-step_uv.y)).a,texture(TEXTURE,UV-vec2(step_uv.x,-step_uv.y)).a));
	float shade=texture(TEXTURE,UV-vec2(0.,step_uv.y*2.)).a;
	float grain=fract(sin(dot(floor(UV*vec2(960.,224.)),vec2(17.1,61.3)))*43758.);
	float vein=sin(UV.y*72.+sin(UV.x*95.)*2.);
	float patina=.48+.21*cos(UV.y*13.-1.)+.13*grain+.048*vein;
	float ray=exp(-abs(UV.x+.13*UV.y-sunlight)*10.);
	vec3 metal=mix(vec3(.65,.40,.16),vec3(1.,.93,.72),patina);
	metal+=(hi-lo)*vec3(.49,.44,.32)+ray*vec3(.36,.3,.19);
	if(abs(UV.x-.5)<.024 && abs(UV.y-.48)<.2 && glyph.r>.85) metal=mix(vec3(1.,.73,.32),vec3(1.,.99,.89),1.-smoothstep(0.,.01,abs(UV.x-.5)));
	if(glyph.r<.7) metal*=.53;
	float shadow=max(.85*rim,shade*.65);
	COLOR=vec4(mix(vec3(.049,.063,.088),metal,glyph.a),max(glyph.a,shadow)*opacity);
}