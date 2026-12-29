shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 pigment;
varying float density;

void vertex() {
	// Each supplementary spray has its own fade distance so entire
	// crowns never change density at once as the camera approaches.
	float depth = length(MODELVIEW_MATRIX[3].xyz);
	float cutoff = 12.0+56.0*COLOR.a;
	density = 1.0;
	if (COLOR.a>0.0) {
		if (IN_SHADOW_PASS || depth>=cutoff) VERTEX = vec3(0.0);
		else density = 1.0-smoothstep(cutoff-8.0,cutoff,depth);
	}
	float stand = sin(dot(MODEL_MATRIX[3].xz,vec2(0.179,0.413)));
	pigment = pow((COLOR.rgb + 0.055) / 1.055,vec3(2.4));
	pigment *= vec3(1.0)+stand*vec3(0.126,0.045,-0.086);
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	ALBEDO = pigment * leaf.rgb;
	ALPHA = leaf.a*density;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	ROUGHNESS = 1.0;
	// Bent normals across each cluster keep the lower crown in soft shade.
	BACKLIGHT = ALBEDO * vec3(0.48, 0.51, 0.34);
}
