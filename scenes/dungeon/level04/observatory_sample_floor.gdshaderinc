// E/D/I finish only. Surface relief, contact dirt and wear never move vertices.
uniform vec4 archive_contacts[9];
uniform float archive_angles[9];
float sample_contact(vec2 p, vec2 centre, vec2 half_size) {
	vec2 delta = max(abs(p-centre)-half_size,vec2(0.0));
	return exp(-dot(delta,delta)*18.0);
}
float archive_contact(vec2 p) {
	float contact = 0.0;
	for (int i = 0; i < 9; i++) {
		vec4 item = archive_contacts[i];
		vec2 delta = p-item.xy;
		float c = cos(archive_angles[i]), s = sin(archive_angles[i]);
		vec2 local = vec2(c*delta.x-s*delta.y,s*delta.x+c*delta.y);
		if (item.z > 0.0) contact = max(contact,sample_contact(local,vec2(0.0),item.zw));
	}
	return contact;
}
float sample_use(vec2 p, int theme) {
	if (theme == 4) {
		return archive_contact(p);
	}
	if (theme == 3) return exp(-pow((length(p-vec2(-1.0,0.0))-2.65)*2.2,2.0));
	return exp(-pow((length(p)-2.55)*2.1,2.0));
}
vec3 sample_stone_colour(vec3 stone, vec2 p, int theme) {
	float use = sample_use(p,theme);
	float dust = bg_noise(p*2.1+vec2(13.6,4.2));
	float contact = 0.0;
	if (theme == 4) {
		contact = archive_contact(p);
		stone *= vec3(1.03,1.015,0.96);
	} else if (theme == 3) {
		stone *= vec3(0.88,0.94,0.99);
		contact = exp(-pow((length(p-vec2(-1.0,0.0))-2.27)*6.0,2.0));
	} else {
		stone *= vec3(0.94,0.98,1.02);
		contact = exp(-pow((length(p)-2.32)*5.0,2.0));
	}
	return stone*(1.0-contact*0.23-use*dust*0.10);
}
float sample_relief(vec2 p, vec2 slabs, int theme) {
	vec2 q = p/slabs;
	if (theme == 8) q = vec2(atan(p.y,p.x)*5.5,length(p))/slabs;
	q.x += mod(floor(q.y),2.0)*0.5;
	vec2 edge = min(fract(q),1.0-fract(q))*slabs;
	float joint = smoothstep(0.006,0.055,min(edge.x,edge.y));
	return joint*0.011+bg_noise(p*38.0)*0.0015;
}
