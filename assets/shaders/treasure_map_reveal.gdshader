shader_type canvas_item;
render_mode unshaded;
uniform sampler2D hidden_paper : source_color, filter_linear;
uniform vec2 centers[7];
uniform float revealed[7];
uniform vec4 regions[7];
void fragment() {
	// Hide the actual ink independently of the translucent clouds. Keep map furniture visible.
	float amount = 1.0;
	for (int i=0; i<7; i++) {
		vec2 delta = abs(UV-regions[i].xy);
		vec2 inside = 1.0-smoothstep(regions[i].zw-vec2(.012),regions[i].zw,delta);
		amount=min(amount,mix(1.0,smoothstep(0.0,1.0,revealed[i]),inside.x*inside.y));
	}
	vec4 explored = texture(TEXTURE,UV);
	COLOR = mix(texture(hidden_paper,UV),explored,amount);
}
