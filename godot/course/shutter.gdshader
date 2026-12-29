shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_z : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 travel;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

void fragment() {
	// Project the short distance travelled while the shutter is open.
	// The captured 3D scene is linear HDR. The rider and HUD stay in focus.
	vec2 uv = SCREEN_UV;
	vec2 p = uv - vec2(.5,.57);
	float edge = smoothstep(.14,.52,length(p * vec2(1.,.74)));
	if (edge < .02) discard;
	float z = textureLod(scene_z,uv,0.).r;
	if (z < .001 || z > .075) discard;
	vec4 view = INV_PROJECTION_MATRIX*vec4(uv*2.-1.,z,1.);
	vec4 projected = PROJECTION_MATRIX*vec4(view.xyz+travel*view.w,view.w);
	vec2 offset = .5*projected.xy/projected.w+.5-uv;
	vec2 span = offset * VIEWPORT_SIZE;
	float pixels = length(span);
	float limit = min(pixels,VIEWPORT_SIZE.y*.009)*edge;
	if (limit < .55) discard;
	vec2 step_uv = offset * (limit/max(.001,pixels)) * .25;
	vec3 rgb = textureLod(scene,uv,0.).rgb*1.4;
	float total = 1.4;
	for(int i=-2;i<=2;i++) {
		if (i==0) continue;
		vec2 q = uv+float(i)*step_uv;
		float dz = abs(z-textureLod(scene_z,q,0.).r);
		float weight = (1.-smoothstep(.05,.3,dz/max(z,.001)))*(1.-.135*abs(float(i)));
		rgb += textureLod(scene,q,0.).rgb*weight;
		total += weight;
	}
	ALBEDO = rgb/total;
}
