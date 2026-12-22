shader_type canvas_item;
render_mode unshaded;
uniform sampler2D hidden_paper : source_color, filter_linear;
uniform vec2 centers[7];
uniform float revealed[7];
uniform vec4 regions[7];
// Static paper coordinates keep stains fixed while the fog rolls away.
float fleck(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(fleck(i),fleck(i+vec2(1,0)),f.x),
		mix(fleck(i+vec2(0,1)),fleck(i+vec2(1)),f.x),f.y);
}
float tide_mark(vec2 p, vec2 radius, float warp) {
	float d = length(p/radius)+warp;
	return .48*(1.-smoothstep(.6,1.1,d))+.52*(1.-smoothstep(.01,.095,abs(d-.91)));
}
void fragment() {
	// Hide the actual ink independently of the translucent clouds. Keep map furniture visible.
	float amount = 1.0;
	for (int i=0; i<7; i++) {
		vec2 delta = abs(UV-regions[i].xy);
		vec2 inside = 1.0-smoothstep(regions[i].zw-vec2(.012),regions[i].zw,delta);
		amount=min(amount,mix(1.0,smoothstep(0.0,1.0,revealed[i]),inside.x*inside.y));
	}
	vec4 explored = texture(TEXTURE,UV);
	vec4 paper = mix(texture(hidden_paper,UV),explored,amount);
	// Grade both sheets together, keeping dark ink and worn edges distinct.
	float value = dot(paper.rgb, vec3(.213,.715,.072));
	float fibre = smoothstep(.14,.59,value);
	vec2 p = UV*vec2(1.5,1.);
	float mottling = grain(p*15.3)*.58+grain(p*46.)*.28+grain(p*119.)*.14;
	float warp = (mottling-.5)*.52;
	vec2 edge = min(UV,1.-UV)*vec2(1.5,1.);
	float wear = 1.-smoothstep(.006,.115,min(edge.x,edge.y)+warp*.13);
	float stain = tide_mark(p-vec2(.19,.76),vec2(.115,.076),warp)
		+tide_mark(p-vec2(1.29,.13),vec2(.148,.094),warp)
		+tide_mark(p-vec2(.58,.37),vec2(.065,.048),warp);
	float age = .10*wear+.066*stain+.035*smoothstep(.60,.78,mottling);
	// Preserve the atlas's original creases, ragged silhouette and ink values.
	// One straw-coloured stock. Roll off pale areas while keeping the fine ink.
	float detail = value-.62;
	detail /= 1.0+max(detail,0.0)*6.0;
	vec3 stock = vec3(.817,.691,.414);
	stock += (mottling-.5)*.035-age*vec3(.84,1.,.86);
	vec3 ink = vec3(value)+(paper.rgb-value)*.59;
	vec3 parchment = mix(ink, stock+detail, fibre);
	COLOR = vec4(clamp(parchment,0.0,1.0),paper.a);
}
