shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D cliff : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D scrub : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 p = point.xz;
	// Unwrap along the arc, away from the camera-facing radial axis.
	vec2 uv = vec2(atan(p.y,p.x)*462.,-point.y+length(p)*.13)*.056;
	vec3 rocks = texture(cliff,uv).rgb;
	float brush = texture(scrub,p*.036).g;
	float coast = smoothstep(-.4,4.7,point.y);
	float haze = smoothstep(412.,643.,length(p));
	vec3 stone = COLOR.rgb * (.45+rocks*1.65+brush*.61);
	vec3 island = mix(stone,COLOR.rgb,haze*.72)*vec3(.80,.95,1.12);
	float waterline = 1.-smoothstep(.23,1.48,abs(point.y-.31)+brush*.7);
	island = mix(island*(.71+.29*coast),vec3(.15,.20,.24),.18);
	ALBEDO = mix(island,vec3(.37,.48,.51),waterline*.23);
}
