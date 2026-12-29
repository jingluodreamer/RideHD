shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float stripe = 0.5 + 0.5 * sin(FRAGCOORD.y * 1.57);
	float distance_fade = smoothstep(4.5, 8.5, -VERTEX.z) * (1.0 - smoothstep(125.0, 158.0, -VERTEX.z));
	ALBEDO = mix(vec3(0.015, 0.52, 0.80), vec3(0.60, 1.0, 1.0), rim);
	ALPHA = distance_fade * (0.15 + 0.46 * rim + 0.10 * stripe);
}
