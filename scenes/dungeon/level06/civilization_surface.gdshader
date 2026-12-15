shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(.35,.38,.41,1);
uniform float kind = 1.0;
varying vec3 local;
void vertex() { local=VERTEX; }
void fragment() {
	float grain=sin(local.x*83.0+sin(local.z*61.0))*sin(local.y*73.0)*.018;
	float hammered=sin(local.x*12.0+local.z*9.0)*sin(local.y*13.0)*.018;
	ALBEDO=tint.rgb*(.98+grain+hammered);
	METALLIC=kind>.5 ? .62 : .015;
	SPECULAR=kind>.5 ? .45 : .23;
	ROUGHNESS=kind>.5 ? .47+hammered : .76;
	NORMAL_MAP=vec3(.5+grain*.35,.5+hammered*.35,1.0);
	NORMAL_MAP_DEPTH=.10;
}
