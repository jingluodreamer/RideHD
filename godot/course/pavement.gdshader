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
uniform int climate;
uniform bool urban;
uniform bool coastal;
uniform bool forest;
uniform sampler2D record_path : filter_nearest, repeat_disable;
uniform int record_size;
varying vec2 recorded_lane;

void vertex() {
	recorded_lane = vec2(0.);
	if (record_size>0) {
		int i = int(round(UV.y/4.88))-50;
		if (i>=0 && i<=record_size) {
			float sample_x = texelFetch(record_path,ivec2(min(i,record_size-1),0),0).r*255.;
			recorded_lane = vec2((sample_x-128.)/14.,step(.5,sample_x));
		}
	}
}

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
	if (climate == 3 || climate == 4) {
		float cover = smoothstep(-.16,.2,-edge+(fleck-.5)*.62);
		vec3 dust = field_color * (.65+.24*wear+.42*off.r);
		if (climate==4) {
			float ripple = sin(.36*z+7.1*x+off.g*4.+2.1*sin(z*.41));
			dust *= (.82+.11*ripple+.25*grass.g+.14*off.b);
		}
		dirt = mix(dirt,dust,cover);
		road = mix(road,dust,.63*cover);
	} else if (climate == 1 || climate == 2 || climate == 5 || climate == 7) {
		// Long broken strips of colour in the damp wheel tracks.
		float stripe = sin(1.68*x+grain.x*1.7+fleck*2.3+sin(z*.91)*.24);
		float pool = smoothstep(.18,.95,stripe)*smoothstep(.49,.96,wear);
		pool *= .18+1.36*texture(roughness_tex,vec2(.082*x,.73*z)).r;
		vec3 neon = climate!=2 ? mix(vec3(.98,.04,.34),vec3(.03,.57,1.),step(0.,x))
							: mix(vec3(.95,.28,.032),vec3(.74,.05,.35),step(0.,x));
		if (climate==7) neon = mix(vec3(.82,.32,.066),vec3(.32,.57,.75),step(0.,x));
		float lamp = .18+.82*pow(.5+.5*sin(z*.268+sign(x)),3.);
		float spill = smoothstep(.9,6.9,ax)*smoothstep(-.42,.32,edge);
		EMISSION = neon * lamp * spill * (.012+.21*pool) * (climate!=2 ? 1. : .51);
		rough = mix(rough,climate!=2 ? .22 : .41,.51+.39*pool);
		if (climate!=2) {
			road *= vec3(.58,.65,.81);
			EMISSION += vec3(.24,.35,.50)*paint*.34;
		}
	}
	if (climate==10) {
		dirt = mix(off*vec3(.34,.41,.52),vec3(.48,.58,.76),smoothstep(.41,.79,grass.g)*.38);
		EMISSION += paint * vec3(.11,.19,.27);
	} else if (climate==9) {
		dirt *= vec3(1.43,.85,.48);
	}
	// The two bridge spans run across the bay. Ripples break the
	// reflections up laterally while the bridge edge stays in focus.
	if ((climate==1 || climate==7 || (climate==5 && x<0.)) && edge < -2.3) {
		float bay = mod(z/4.88-50.,420.);
		float depth = climate==5 ? 4. : max(min(bay-85.,151.-bay),min(bay-329.,378.-bay));
		if (climate==7) {
			float river = mod(z/4.88-50.,298.);
			depth = min(river-64.,130.-river);
		}
		if (climate==1 && x<0.) depth = max(depth,min(bay-183.,259.-bay));
		float mask = smoothstep(.0,3.,depth)*smoothstep(2.3,2.7,-edge);
		float ripples = texture(grit,vec2(x*.14,z*.46)).r;
		float lamp = pow(max(.0,cos(z*.28+1.84*ripples)),4.);
		vec3 glint = mix(vec3(.052,.31,.58),vec3(.39,.043,.18),.5+.5*sin(z*.13));
		if (climate==7) glint = vec3(.27,.15,.07);
		EMISSION += mask*(vec3(.003,.019,.046)+glint*lamp*ripples*.87);
		dirt *= 1.-mask*.94;
	}
	if (record_size>0) {
		float dx_path = abs(x-recorded_lane.x);
		float mask = smoothstep(.995,1.,recorded_lane.y)*(1.-smoothstep(57.,106.,-VERTEX.z));
		mask *= step(z,finish_z)*smoothstep(.1,.7,d);
		float shaft = line(dx_path,.066,aa)*.61;
		float arrow = line(mod(z+dx_path*1.78,12.2)-5.,.21,za)*(1.-smoothstep(.22,.31,dx_path));
		float guide = mask*max(shaft,arrow);
		road = mix(road,vec3(.014,.52,.43),guide);
		EMISSION += vec3(.021,1.18,.91)*guide;
	}
	float roadside = smoothstep(-.025,.045,max(-edge,-edge+(fleck-.85)*.18));
	ALBEDO = mix(road,dirt,roadside);
	ROUGHNESS = mix(rough,.96,roadside);
	SPECULAR = mix(.34,.17,roadside);
}
