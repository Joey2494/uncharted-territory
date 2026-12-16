shader_type spatial;
varying vec3 local;
void vertex() { local=VERTEX; }
void fragment() {
	float seam=abs(sin(local.y*2.7+sin(local.x*11.0+local.z*9.0)*.42));
	float wound=1.0-smoothstep(.018,.065,seam);
	float drift=.5+.5*sin(local.y*3.0-TIME*.65);
	ALBEDO=mix(vec3(.055,.052,.069),vec3(.13,.08,.14),wound*.7);
	METALLIC=.55;
	ROUGHNESS=.73;
	EMISSION=vec3(.10,.025,.095)*wound*(.4+drift*.35);
}
