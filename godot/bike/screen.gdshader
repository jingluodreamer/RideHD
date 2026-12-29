shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;

void fragment() {
	// A lightly smoked bubble with a dark frit along its mounting edge.
	float grazing = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.), 4.);
	float edge = abs(UV.x);
	float rim = smoothstep(.895,.98,edge);
	float tint = 1.-smoothstep(.015,.374,UV.y-.12*edge);
	float lip = smoothstep(.965,.991,UV.y);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float sky = smoothstep(-.09,.19,ray.y);
	ALBEDO = mix(vec3(.012,.038,.055),vec3(.003,.005,.009),tint);
	ALPHA = mix(.206+.30*tint,.91,max(rim,grazing));
	ROUGHNESS = .091;
	SPECULAR = .76;
	METALLIC = .12;
	EMISSION = vec3(.15,.22,.27)*sky*(.055+grazing*.28+lip*.56);
}
