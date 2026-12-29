shader_type sky;

uniform bool desert;
uniform bool aurora;
uniform bool overcast;
uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_enable;

float noise(vec2 p) {
	return fract(sin(dot(p,vec2(27.93,58.53)))*43573.45);
}

void sky() {
	vec3 view = EYEDIR;
	float h = max(0.,view.y);
	float arc = pow(h,.64);
	vec3 rim = desert ? vec3(1.37,.39,.14) : vec3(.051,.079,.196);
	vec3 mid = desert ? vec3(.225,.065,.217) : vec3(.015,.031,.114);
	vec3 top = desert ? vec3(.034,.022,.135) : vec3(.002,.005,.028);
	vec3 air = mix(rim,mid,smoothstep(0.,.39,arc));
	air = mix(air,top,smoothstep(.28,.83,arc));
	vec2 p = view.xz/max(.055,h+.065);
	float veil = smoothstep(.36,.66,texture(clouds,p*vec2(.082,.16)).g);
	air += veil * (desert ? vec3(.23,.053,.027) : vec3(.015,.018,.032));
	vec3 disk = normalize(desert ? vec3(.34,.137,-1.) : vec3(-.46,.296,-1.));
	if (aurora) disk=normalize(vec3(.83,.361,-1.));
	float d = distance(view,disk);
	vec3 light = desert ? vec3(1.,.39,.09) : vec3(.41,.64,1.);
	air += light * (1.-smoothstep(.039,.042,d))*3.8;
	air += light * .0075/(.012+d*d);
	vec2 stars = vec2(atan(view.x,view.z),asin(clamp(view.y,-1.,1.)))*290.;
	float pin = smoothstep(.995,1.,noise(floor(stars)))*(1.-smoothstep(.05,.31,length(fract(stars)-.5)));
	air += vec3(.56,.67,1.)*pin*smoothstep(.12,.43,h);
	if (aurora) {
		// Integer harmonics meet at the angular seam as the camera turns.
		float a = atan(view.x,-view.z);
		float base = .204+.071*sin(a*4.-.47)+.046*sin(a*9.+.5)+.017*cos(a*15.);
		float y = h-base;
		float sheet = smoothstep(-.038,.019,y)*(1.-smoothstep(.01,.245,y));
		float streamer = texture(clouds,view.xz*.46+vec2(.0,y*.16)).g;
		float ray = .64+.31*streamer+.049*cos(a*378.+y*7.5);
		air += mix(vec3(.029,1.05,.52),vec3(.45,.14,.89),smoothstep(.015,.15,y))*sheet*ray;
		air += vec3(.018,.41,.29)*exp(-abs(y+.041)*32.)*ray;
	} else if (overcast) {
		air = mix(vec3(.047,.071,.111),vec3(.18,.26,.32),veil*.74);
		rim = vec3(.16,.21,.31);
	}
	COLOR = mix(rim*.24,air,smoothstep(-.16,.015,view.y));
}
