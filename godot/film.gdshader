shader_type canvas_item;
render_mode unshaded;
uniform bool enhance = true;

// Cubic reconstruction of the user's original Cinepak frames. Sampling
// the low-frequency chroma along the luma contour reduces block edges.
vec4 kernel(float t) {
	float t2 = t*t;
	return vec4(-.5*t + t2 - .5*t2*t,
		1. - 2.5*t2 + 1.5*t2*t,
		.5*t + 2.*t2 - 1.5*t2*t,
		-.5*t2 + .5*t2*t);
}
float luma(vec3 c) { return dot(c,vec3(.299,.587,.114)); }
vec3 cubic_row(sampler2D tex,vec2 p,float step_x,vec4 k) {
	return textureLod(tex,p-vec2(step_x,0.),0.).bgr*k.x
		+textureLod(tex,p,0.).bgr*k.y
		+textureLod(tex,p+vec2(step_x,0.),0.).bgr*k.z
		+textureLod(tex,p+vec2(2.*step_x,0.),0.).bgr*k.w;
}
vec3 reconstruct(sampler2D tex,vec2 uv,vec2 px) {
	vec2 grid = uv/px-.5;
	vec2 q = fract(grid);
	vec2 origin = (floor(grid)+.5)*px;
	vec4 u = kernel(q.x);
	vec4 v = kernel(q.y);
	vec3 spline = cubic_row(tex,origin-vec2(0.,px.y),px.x,u)*v.x
		+cubic_row(tex,origin,px.x,u)*v.y
		+cubic_row(tex,origin+vec2(0.,px.y),px.x,u)*v.z
		+cubic_row(tex,origin+vec2(0.,2.*px.y),px.x,u)*v.w;
	vec3 a = texture(tex,uv-vec2(.67*px.x,0.)).bgr;
	vec3 b = texture(tex,uv+vec2(.67*px.x,0.)).bgr;
	vec3 c = texture(tex,uv-vec2(0.,.67*px.y)).bgr;
	vec3 d = texture(tex,uv+vec2(0.,.67*px.y)).bgr;
	vec2 grad = vec2(luma(b-a),luma(d-c));
	float edge = length(grad);
	vec2 tangent = vec2(-grad.y,grad.x)/max(.012,edge);
	vec3 along = .5*(texture(tex,uv-tangent*px*.61).bgr+texture(tex,uv+tangent*px*.61).bgr);
	vec3 mid = (a+b+c+d)*.25;
	vec3 rgb = mix(spline,along,.29*smoothstep(.035,.26,edge));
	float detail = luma(spline-mid);
	vec3 chroma = mix(rgb-vec3(luma(rgb)),mid-vec3(luma(mid)),.22);
	rgb = chroma+vec3(luma(rgb)+.13*clamp(detail,-.13,.13));
	return clamp(rgb,vec3(0.),vec3(1.));
}
void fragment() {
	if (!enhance || TEXTURE_PIXEL_SIZE.x <= 1./1280.) {
		COLOR = vec4(texture(TEXTURE,UV).bgr,1.);
	} else {
		COLOR = vec4(reconstruct(TEXTURE,UV,TEXTURE_PIXEL_SIZE),1.);
	}
}
