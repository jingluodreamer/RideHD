shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform bool trellis = false;
instance uniform vec4 sight_end = vec4(0.);
instance uniform vec3 sight_origin;
varying vec3 tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float ripple = sin(dot(origin.xz,vec2(0.41,0.67))+TIME*1.49+VERTEX.x*2.93);
	if (!trellis) VERTEX.z += ripple*smoothstep(0.79,1.81,VERTEX.y)*0.033;
	tint = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4));
	if (!trellis) tint *= INSTANCE_CUSTOM.rgb;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (trellis) {
		ALBEDO = tint;
		ALPHA = 1.;
		ROUGHNESS = UV.x;
		METALLIC = max(UV.y,.0);
	} else if (UV.x<0.0) {
		// Small hanging bunches use staggered berries with a tapered outline.
		vec2 p = vec2(-UV.x-1.0,UV.y);
		vec2 q = p * vec2(5.0,7.0);
		q.x += 0.5*mod(floor(q.y),2.0);
		vec2 bulb = fract(q)-0.5;
		float width = 0.25+0.225*cos(3.56*(p.y-0.153));
		float light = 1.1-dot(bulb-vec2(0.16,-0.21),bulb-vec2(0.16,-0.21));
		ALBEDO = tint*(0.65+0.74*light);
		ALPHA = step(abs(p.x-0.5),width) * step(dot(bulb,bulb),0.314);
	} else {
		vec4 leaf = texture(leaves,UV*0.5);
		ALBEDO = leaf.rgb*tint;
		ALPHA = leaf.a;
	}
	if (sight_end.w>0.) {
		vec3 p = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz-sight_origin;
		vec3 ray = sight_end.xyz-sight_origin;
		float t = clamp(dot(p,ray)/max(.01,dot(ray,ray)),0.,1.);
		float d = length(p-ray*t)/mix(.82,1.35,t);
		float seed = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00583))));
		if (smoothstep(.77,1.08,d)<seed) discard;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	if (!trellis) {
		ROUGHNESS = 0.946;
		BACKLIGHT = ALBEDO * vec3(0.356,0.319,0.172);
	}
}
