shader_type canvas_item;
uniform float dialogue;
uniform float narration;
uniform float warmth;
void fragment(){
	vec2 p=UV*2.-1.;
	float edge=smoothstep(.53,1.86,dot(p,p));
	float floor_fade=smoothstep(.67,1.,UV.y);
	float opacity=.14*edge+floor_fade*(.09+.45*narration+.51*dialogue);
	vec3 shadow=mix(vec3(.014,.028,.065),vec3(.072,.039,.028),warmth);
	COLOR=vec4(shadow,min(opacity,.91));
}
