shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_burley;

uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;

float joint(float u, float width) {
	float aa = min(0.5,max(0.001,fwidth(u)*0.55));
	return (1.0 - smoothstep(max(0.0,width-aa),width+aa,abs(fract(u+0.5)-0.5))) * (1.0-smoothstep(0.13,0.52,aa));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float h = UV.x;
	float z = UV.y;
	float fleck = texture(wear,UV*0.322).r;
	float stone = texture(concrete,UV*0.219).r;
	vec3 color = vec3(0.256,0.247,0.221) * (stone + 0.29 + 0.27*fleck);
	float seam = max(joint(z/4.88,0.003),joint(h/2.74,0.007));
	color *= 1.0-0.59*seam;
	if (h<2.74) {
		float grout = max(joint(z/0.381,0.018),joint(h/0.196,0.026));
		vec3 tile = vec3(0.58,0.562,0.476);
		if (h<0.44 || h>2.61) tile = vec3(0.093,0.099,0.097);
		if (abs(h-1.516)<0.104) tile = vec3(0.644,0.125,0.032);
		if (abs(h-1.703)<0.025) tile = vec3(0.57,0.333,0.103);
		color = tile * (0.38+0.914*fleck) * (1.0-grout*0.392);
	}
	ALBEDO = color;
	ROUGHNESS = h<2.74 ? 0.393 : 0.865;
	SPECULAR = 0.236;
	// Sky illumination is occluded inside the bore. A weak bounce keeps
	// recesses legible between the pools of light from the overhead lamps.
	EMISSION = color * vec3(0.117,0.131,0.149);
}
