shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, fog_disabled;

uniform vec4 shore[43];
uniform int points;
uniform vec3 rocks[16];
uniform int groups;
uniform float seconds;
uniform sampler2D chop : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D silhouette : repeat_enable, filter_linear_mipmap;
varying vec2 surface;
varying vec2 depth;
varying float crest;
varying float reef;

void vertex() {
	// A single grid covers the bay. Extending a strip perpendicular to each
	// tile would fold the sea over itself at the hairpins.
	surface = VERTEX.xz + MODEL_MATRIX[3].xz;
	vec2 ray = surface - CAMERA_POSITION_WORLD.xz;
	float reach = max(.05,length(ray));
	ray /= reach;
	float nearest = 1e7;
	float ceiling = MODEL_MATRIX[3].y;
	float land = ceiling;
	float inland = 0.;
	for (int i = 1; i < points; ++i) {
		vec3 p = shore[i-1].xyz;
		vec3 ab = shore[i].xyz - p;
		float t = clamp(dot(surface-p.xz,ab.xz)/max(.1,dot(ab.xz,ab.xz)),0.,1.);
		vec3 q = p + ab*t;
		float d = distance(q.xz,surface);
		if (d < nearest) {
			nearest = d;
			land = q.y;
			inland = dot(surface-q.xz,vec2(-ab.z,ab.x))*inversesqrt(max(.1,dot(ab.xz,ab.xz)));
		}
		// Stay below the pavement on descending sections. The constraint
		// relaxes offshore, where swells should meet a level horizon.
		float safe = mix(shore[i-1].w,shore[i].w,t);
		ceiling = min(ceiling,q.y - 1.23 + max(0.,d-safe)*.26);
		// At a low hairpin the line of sight to the next ribbon can cross
		// open water. Limit foreground swells along that sight line as well.
		vec2 road = shore[i].xz-CAMERA_POSITION_WORLD.xz;
		float far = dot(ray,road);
		float offset = abs(road.x*ray.y-road.y*ray.x);
		if (far>reach && shore[i].y<CAMERA_POSITION_WORLD.y) {
			float target = mix(CAMERA_POSITION_WORLD.y,shore[i].y-1.5,reach/far);
			ceiling = min(ceiling,target+max(0.,offset-shore[i].w)*.34);
		}
	}
	// The sea continues offshore, but stays below inland valleys.
	float range = length(VERTEX.xz);
	float bank = smoothstep(6.,65.,inland)*(1.-smoothstep(210.,357.,range));
	ceiling = mix(ceiling,min(ceiling,land-9.),bank);
	reef = 64.;
	for (int i = 0; i < groups; ++i) {
		reef = min(reef,distance(surface,rocks[i].xy)-rocks[i].z);
	}
	float edge = min(6.85+max(0.,land-ceiling-1.1)*.77,11.4);
	depth = vec2(nearest-edge,range);
	float phase = seconds;
	float ripple = sin(dot(surface,vec2(.475,.098))-phase*1.83);
	float swell = sin(dot(surface,vec2(.247,-.212))-phase*1.34);
	float runup = sin(nearest*.645+phase*1.95+sin(surface.x*.112+surface.y*.138)*.71);
	float shallows = 1.-smoothstep(0.,19.,depth.x);
	crest = mix(swell,runup,shallows);
	VERTEX.y = ceiling - MODEL_MATRIX[3].y + (.078*ripple+.13*crest)*(1.-smoothstep(46.,173.,range));
}

void fragment() {
	vec2 p = surface;
	float d = depth.x;
	float r = depth.y;
	float t = seconds;
	vec2 wind = vec2(.017,.007);
	vec2 current = texture(chop,p*vec2(.0043,.0091)-wind*t*.22).rg-.5;
	vec2 swell = p * vec2(.021,.032) - wind*t + current*.087;
	vec2 chop_a = p * vec2(.17,.084) - vec2(.069,.017)*t;
	vec2 chop_b = mat2(vec2(.8,.6),vec2(-.6,.8))*p*.122 - vec2(.021,.05)*t;
	vec2 a = texture(chop,chop_a).rg-.5;
	vec2 b = texture(chop,chop_b).gr-.5;
	vec2 h = texture(chop,swell).rg-.5;
	float fade = smoothstep(22.,133.,r);
	vec2 normal = (a*.49+b*.28)*(1.-fade*.83)+h*.34+current*.26;
	float swell_a = dot(p,vec2(.475,.098))-1.83*t;
	float swell_b = dot(p,vec2(.247,-.212))-1.34*t;
	normal += vec2(.037,.016)*cos(swell_a)*(1.-smoothstep(1.,3.,fwidth(swell_a)));
	normal += vec2(.024,-.028)*cos(swell_b)*(1.-smoothstep(1.,3.,fwidth(swell_b)));
	normal *= 1.-.62*smoothstep(45.,172.,r);
	vec3 n = normalize(vec3(normal.x,1.,normal.y));
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	float fresnel = pow(1.-clamp(dot(n,eye),.0,1.),4.);
	vec3 reflected = reflect(-eye,n);
	float angle = atan(-eye.z,-eye.x)/TAU+.5+.019*current.x+.009*h.y;
	float cap = textureLod(silhouette,vec2(angle,.5),.9+1.2*fade).r*(255./1800.);
	float shade = smoothstep(.003,.083,cap)*(1.-smoothstep(cap-.02,cap+.16,eye.y+.62*normal.y));
	vec3 sky = mix(vec3(.28,.43,.56),vec3(.13,.32,.51),smoothstep(.02,.48,reflected.y));
	vec3 deep = vec3(.006,.046,.080);
	vec3 shallow = vec3(.009,.098,.116);
	float shoal = 1.-smoothstep(.4,29.,d+h.x*10.+h.y*6.+current.y*7.);
	vec3 sea = mix(deep,shallow,shoal)*(.93+h.y*.53+crest*.087+current.x*.47);

	// Offset the breaking fronts with the local flow. Aerated foam wraps
	// around the individual stacks and disperses behind the crest.
	float foam = 0.;
	if (d<32.) {
		float tide = d*.93+t*2.38+3.7*h.x+1.15*b.y+3.9*current.x;
		float line = sin(tide)+.62*h.y+.38*a.x;
		float white = smoothstep(.65,1.12,line)*(1.-smoothstep(3.,23.,d));
		float fringe = 1.-smoothstep(.11,3.5,d+h.y*3.+.65*cos(t*.8+p.x*.102));
		float lace = texture(chop,chop_a*.83+wind*t*.5+h*.21).r;
		float splash = 1.-smoothstep(.61,3.01,reef+.84*cos(2.*t+1.4*reef)+2.33*b.x);
		foam = clamp(white*.87+fringe*.79+splash*.89,0.,1.)*smoothstep(.24,.64,lace+.26*a.y);
	}
	vec3 spray = vec3(.66,.84,.81);
	float haze = 1.-exp(-max(0.,r-21.)*.00205);
	vec3 air = vec3(.365,.478,.54);
	float shadow = shade*smoothstep(24.,144.,r);
	shadow *= clamp(.78+.68*h.y+.41*current.x,.50,1.);
	NORMAL = mat3(VIEW_MATRIX)*n;
	ALBEDO = mix(sea,spray,foam)*(1.-haze)*(1.-shadow*.34);
	METALLIC = .22;
	ROUGHNESS = mix(.17+.13*fade,.68,foam);
	SPECULAR = mix(.16,.12,foam)*(1.-.53*shadow);
	// A warm glint tracks the low western sun in the panorama.
	float spec = max(0.,dot(reflected,vec3(-.97528,.15272,.15969)));
	float glint = .16*pow(spec,30.)+mix(2.65,.54,fade)*pow(spec,mix(650.,154.,fade));
	vec3 flash = vec3(1.,.84,.59)*glint;
	float sky_light = .09+.12*fade+.35*current.y+.26*h.y;
	vec3 radiance = sea*.26+sky*fresnel*max(.03,sky_light)+flash;
	EMISSION = mix(mix(radiance,spray*.14,foam),air,haze)*(1.-.32*shadow);
}
