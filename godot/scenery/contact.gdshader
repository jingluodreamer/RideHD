shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	// UVs cover [-1, 1] in the local contact plane. A rounded footprint
	// under the chassis blends into four smaller tyre contact patches.
	float dist = length(UV * UV);
	ALBEDO = vec3(0.006, 0.008, 0.011);
	ALPHA = COLOR.r * (1.0 - smoothstep(0.11,1.0,dist));
}
