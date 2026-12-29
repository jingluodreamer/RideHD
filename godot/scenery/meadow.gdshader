shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

varying vec3 tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(CAMERA_POSITION_WORLD,origin);
	float scale = 1.0-smoothstep(59.0,109.0,d);
	bool poppy = UV.y>1.5;
	bool bloom = INSTANCE_CUSTOM.a>0.78;
	if (scale<0.001 || (poppy && !bloom)) {
		VERTEX = vec3(0.0);
	} else {
		float breeze = sin(origin.x*0.543+origin.z*0.821+TIME*1.336+VERTEX.z*2.514);
		VERTEX.x += 0.085 * breeze * pow(max(VERTEX.y,0.0),2.0);
		VERTEX.y *= scale;
	}
	vec3 hue = poppy ? vec3(1.0) : INSTANCE_CUSTOM.rgb;
	tint = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)) * hue;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.961;
	ALBEDO = tint;
	BACKLIGHT = tint * vec3(0.328,0.259,0.113);
}
