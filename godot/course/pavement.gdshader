shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scenery/asphalt.gdshaderinc"

uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 field_color : source_color = vec3(1.0,0.92,0.72);
uniform float finish_z = -999.0;
uniform float start_z = 253.0;
uniform float lane_width = 3.85;
uniform bool urban;
uniform bool coastal;
uniform bool forest;

float line(float offset, float half_width, float aa) {
	return 1.0 - smoothstep(max(0.0,half_width-aa),half_width+aa,abs(offset));
}

void fragment() {
	// UV is expressed in metres. UV2 stores this cross section's two edge
	// offsets, including lane changes, so paint stays aligned with collisions.
	vec2 p = UV;
	float x = p.x;
	float z = p.y;
	float ax = abs(x);
	float edge = min(x-UV2.x,UV2.y-x);
	float aa = clamp(fwidth(x)*0.65,0.003,0.14);
	float za = clamp(fwidth(z)*0.55,0.003,0.95);
	vec2 tc, fill;
	float coverage;
	asphalt_uv(p,tc,fill,coverage);
	vec3 base = texture(asphalt,tc).rgb;
	float wear = texture(roughness_tex,tc).r;
	vec3 grain = texture(stones,tc).rgb;
	vec2 dx = dFdx(tc), dy = dFdy(tc);
	if (coverage>0.004 && edge>-.05) {
		base = mix(base,textureGrad(asphalt,fill,dx,dy).rgb,coverage);
		wear = mix(wear,textureGrad(roughness_tex,fill,dx,dy).r,coverage);
		grain = mix(grain,textureGrad(stones,fill,dx,dy).rgb,coverage);
	}
	float fleck = texture(roughness_tex,tc*0.39+vec2(.45,.65)).r;
	float at_edge = 1.0-smoothstep(0.,0.9,edge);
	float lane = mod(p.x,lane_width)-0.5*lane_width;
	float wheel = line(abs(lane)-.815, .28, .35);
	float seam = smoothstep(.93,.985,cos(0.29*z+sin(0.84*x)));
	float road_value = (.85 + fleck*.25 - wheel*.165 - at_edge*.085 - seam*.04);
	vec3 road = base*road_value*vec3(.77,.79,.84);
	float fade = 1.-smoothstep(.07,.34,aa);
	float center = line(ax-.12,.065,aa)*fade;
	float dotted = line(mod(z,9.15)-1.60,1.56,za);
	float white = max(line(edge-.20,.075,aa),dotted*line(abs(lane)-lane_width*.5,.063,aa)*step(1.,ax)*step(.70,edge));
	float intact = clamp(.67 + (wear-.65)*.72+(base.r-.12)*1.15,.29,.96);
	intact = mix(intact,.76,smoothstep(20.,70.,-VERTEX.z));
	float paint = max(white*fade,center);
	road = mix(road,vec3(.84,.819,.755),white*fade*intact);
	road = mix(road,vec3(1.,.52,.041),center*intact);
	float d = min(abs(z-finish_z),abs(z-start_z));
	float band = line(d,.49,za);
	float grid = mod(floor(2.*x)+floor(2.*(z-.01)),2.);
	road = mix(road,mix(vec3(.025),vec3(.94),grid),band*intact);
	float rough = clamp(.32 + .56*wear - .10*paint, .45,1.);
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = mix(.22,.08,smoothstep(5.,38.,-VERTEX.z));
	vec3 off = texture(grit,p*.145).rgb;
	vec3 grass = texture(verge,p*.109).rgb;
	vec3 field = grass * field_color * (0.76+0.48*texture(verge,p*.023).r);
	if (forest) {
		field = mix(field,off*vec3(.58,.60,.39),.32);
	}
	if (coastal) {
		field = mix(field,off*.90,.52);
	}
	vec3 dirt = mix(off*vec3(.82,.79,.7),field,smoothstep(1.15,3.3,-edge+grass.r*1.4));
	if (urban && edge<.13) {
		// Use the same 4.88 m tile stations as the roadside shop fronts,
		// with a mown tree bed or a gravel well around the trunk.
		float outer = -edge;
		float lot = z/4.88 + step(0.0,x)*7.0;
		float address = floor((lot+1.5)/3.0);
		float tone = fract(address*0.618034);
		float entry = abs(lot-address*3.0)*4.88;
		vec3 walk = texture(pavement,p*0.28).rgb*vec3(0.86,0.88,0.93);
		vec3 paving = texture(pavement,p.yx*0.19+0.14).rgb;
		paving *= mix(vec3(0.63,0.48,0.45),vec3(0.54,0.59,0.69),tone);
		float path = 1.0-smoothstep(1.09-za,1.11+za,entry);
		paving = mix(paving,walk*0.89,path);
		paving *= 0.72+0.27*fleck+0.39*off.r;
		paving *= 1.0-0.32*line(entry-1.126,0.031,za);
		float edge_aa = clamp(fwidth(outer)*0.55,0.008,0.25);
		dirt = mix(walk,paving,smoothstep(3.52-edge_aa,3.52+edge_aa,outer));
		dirt *= 1.0-0.35*line(outer-3.52,0.051,edge_aa);
		dirt = mix(dirt,field,smoothstep(12.0,16.4,outer));
		float tree = abs(mod(lot+0.5,3.0)-1.5)*4.88;
		bool oak = mod(address,3.0)<0.5;
		vec2 opening = oak ? vec2(5.90,1.41) : vec2(2.40,0.68);
		float shrub = abs(mod(lot+2.5,5.0)-2.5)*4.88;
		if (shrub+0.1<tree) {
			opening = vec2(3.05,0.61);
			tree = shrub;
			oak = false;
		}
		float inset = max(abs(outer-opening.x)-opening.y,tree-opening.y*1.29);
		float soft = clamp(fwidth(inset)*0.59,0.008,0.32);
		vec3 soil = oak ? field*vec3(0.55,0.77,0.44) : off*vec3(0.27,0.24,0.21);
		dirt = mix(soil,dirt,smoothstep(-soft,soft,inset));
		dirt *= 1.0-0.52*line(inset,0.054,soft);
		float curb = line(outer-.13,.126,edge_aa);
		float joint = line(mod(z+0.84,1.68)-0.84,0.016,za)*(1.0-smoothstep(0.03,0.17,za));
		vec3 stone = vec3(.46,.42,.37)*(0.49+0.71*wear-0.47*joint);
		dirt = mix(dirt,stone,curb);
		dirt *= 1.0-line(outer-.27,.018,edge_aa)*.68;
	}
	float roadside = smoothstep(-.025,.045,max(-edge,-edge+(fleck-.85)*.18));
	ALBEDO = mix(road,dirt,roadside);
	ROUGHNESS = mix(rough,.96,roadside);
	SPECULAR = mix(.34,.17,roadside);
}
