shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scenery/asphalt.gdshaderinc"

uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool urban;

float band(float x, float width, float aa) {
	return 1.0-smoothstep(max(0.0,width-aa),width+aa,abs(x));
}

float repeat_line(float x, float period, float width, float aa) {
	return band(mod(x+period*0.5,period)-period*0.5,width,aa);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	// X follows the live course, Y is the distance from the crossing centre.
	// UV2 holds the curving main road edges, not a fixed intersection width.
	vec2 p = UV;
	float lanes = round(COLOR.r*4.0);
	float half_span = 2.44*lanes;
	float kind = round(COLOR.g*3.0);
	float a = abs(p.y);
	float extra = a-half_span;
	float left = UV2.x-p.x;
	float right = p.x-UV2.y;
	float outside = max(left,right);
	float side = right>left ? 1.0 : -1.0;
	vec2 aa = clamp(fwidth(p)*0.59,vec2(0.004),vec2(0.35));
	bool cross = outside>0.0;
	if ((extra>0.0 && cross) || extra>2.61) discard;
	vec2 coord, fill;
	float coverage;
	asphalt_uv(p,coord,fill,coverage);
	vec3 asphalt_rgb = texture(asphalt,coord).rgb;
	float grain = texture(wear,coord).r;
	vec2 dx = dFdx(coord), dy = dFdy(coord);
	if (coverage>0.004) {
		asphalt_rgb = mix(asphalt_rgb,textureGrad(asphalt,fill,dx,dy).rgb,coverage);
		grain = mix(grain,textureGrad(wear,fill,dx,dy).r,coverage);
	}
	vec3 surface = asphalt_rgb*vec3(0.77,0.79,0.84)*(0.86+0.22*grain);
	float white = 0.0;
	float yellow = 0.0;
	float midpoint = (UV2.y+UV2.x)*0.5;
	if (cross) {
		float wheel = repeat_line(p.y+2.44,4.88,0.865,0.38);
		surface *= 1.0-0.082*wheel;
		white = band(extra+0.231,0.079,aa.y);
		if (outside>3.26) {
			float dashed = repeat_line(outside,6.75,1.345,aa.x);
			if (kind<1.5) {
				yellow = band(a-0.108,0.066,aa.y);
				if (lanes>3.0) white = max(white,dashed*band(a-4.88,0.068,aa.y));
			} else {
				white = max(white,dashed*repeat_line(p.y,4.88,0.068,aa.y));
			}
			// The original event selects one-way traffic in either direction.
			float direction = kind<1.5 ? -sign(p.y) : (kind<2.5 ? -1.0 : 1.0);
			if (direction*side<0.0) {
				float t = 7.6-outside;
				float lane = abs(mod(p.y,4.88)-2.44);
				float arrow = band(t+0.33,0.98,aa.x)*band(lane,0.146,aa.y);
				if (t>0.17 && t<1.35) arrow = max(arrow,band(lane,(1.35-t)*0.55,aa.y));
				white = max(white,arrow);
			}
		} else {
			bool approaching = kind<1.5 ? side*p.y>0.0 : (kind<2.5 ? side>0.0 : side<0.0);
			if (approaching) white=max(white,band(outside-2.966,0.168,aa.x));
			if (urban) {
				white=max(white,band(outside-1.347,0.745,aa.x)*repeat_line(p.y,0.891,0.226,aa.y));
			}
		}
	} else {
		if (urban && extra>0.0) {
			float crossing = band(extra-1.107,0.815,aa.y)*repeat_line(p.x,0.893,0.234,aa.x);
			white = max(white,crossing*step(0.11,-outside));
		}
		if ((p.y<0.0 && p.x>0.0) || (p.y>0.0 && p.x<0.0)) {
			white = max(white,band(extra-2.289,0.16,aa.y));
		}
		float wheel = repeat_line(p.x-midpoint+1.925,3.85,0.863,0.496);
		surface *= 1.0 - wheel*0.051;
	}
	float intact = clamp(0.684+(grain-0.65)*0.71+(asphalt_rgb.r-0.12)*1.1,0.36,0.92);
	float opacity = max(white,yellow)*intact*(1.0-smoothstep(0.087,0.33,max(aa.x,aa.y)));
	vec3 paint = mix(vec3(0.84,0.819,0.755),vec3(1.0,0.52,0.041),yellow);
	ALBEDO = mix(surface,paint,opacity);
	ROUGHNESS = clamp(0.32+0.56*grain-0.1*opacity,0.45,1.0);
	SPECULAR = 0.34;
}
