shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform bool snow;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;
varying vec3 weights;

void vertex() {
	local = VERTEX * 0.45;
	weights = pow(abs(NORMAL),vec3(3.0));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(n, NORMAL)<0.0) n = -n;
	NORMAL = normalize(mix(NORMAL,n,0.58));
	vec3 w = weights / max(dot(weights, vec3(1.0)),0.001);
	vec3 grit = texture(rock,local.xy).rgb*w.z + texture(rock,local.xz).rgb*w.y
		+ texture(rock,local.yz).rgb*w.x;
	float value = dot(grit,vec3(0.33,0.52,0.15));
	ALBEDO = mix(vec3(value),grit,0.13) * COLOR.rgb * vec3(1.19,1.22,1.36);
	if (snow) {
		float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
		ALBEDO = mix(ALBEDO,vec3(.71,.85,1.),smoothstep(.48,.78,up+value*.26));
	}
	ROUGHNESS = 0.94;
}
