shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

instance uniform vec4 torso;
instance uniform float clearance = -1.;

void fragment() {
	// In bike space, the dense contact ellipses sit directly under the
	// axles. Diffuse skylight is occluded across the width of the engine.
	vec2 p = (UV-.5)*vec2(1.05,2.88);
	vec2 axle = vec2(p.x,abs(p.y)-.715);
	float tyres = exp(-dot(axle*vec2(43.,15.),axle));
	float core = exp(-dot(axle*vec2(87.,83.),axle));
	float belly = exp(-dot(p*vec2(13.,1.36),p));
	ALBEDO = vec3(.003,.004,.006);
	ALPHA = (1.-(1.-.71*tyres)*(1.-.56*belly)*(1.-.6*core))*(1.-smoothstep(.4,.51,abs(p.x)));
	if (clearance>=0.) {
		vec2 v = torso.xy-torso.zw;
		vec2 q = p-torso.zw;
		q -= v*clamp(dot(q,v)/max(dot(v,v),.001),-.5,1.27);
		float contact = exp(-dot(q,q)*13.)*(1.-smoothstep(.36,.51,abs(p.x)));
		ALPHA = .68*contact*(1.-smoothstep(.16,.72,clearance));
	}
}
