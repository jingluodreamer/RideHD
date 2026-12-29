shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "livery.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.64, 0.02, 0.015);
uniform float brake = 0.0;
uniform bool night;
uniform float siren = 0.0;
uniform float rolling = 0.0;
uniform int model = 0;
uniform float trim = 0.0;
uniform float number = 0.0;
uniform bool police = false;
uniform int entrant = -1;
uniform vec2 tail_offset = vec2(0.);
uniform bool short_cowl = false;
instance uniform int component = 0;

varying vec3 local;
varying vec3 albedo;
varying float cavity;

// Approximate the solid angle covered by each neighbouring assembly at a
// vertex. This keeps the inside of the frame shaded as the wheel rotates,
// including on the performance preset where screen-space AO is off.
float blocked(vec3 toward, vec3 n, float radius) {
	float d2 = max(dot(toward,toward),.0001);
	float cos_angle = dot(n,toward)*inversesqrt(d2);
	return smoothstep(-.42,.93,cos_angle)*min(radius*radius/d2,1.);
}

void vertex() {
	local = VERTEX;
	albedo = pow(COLOR.rgb, vec3(2.2));
	cavity = 1.;
	if (component==1 || component==2) {
		float r = length(local.yz);
		float h = .315 + (mat3(MODEL_MATRIX)*VERTEX).y;
		float lip = smoothstep(.177,.216,r)*(1.-smoothstep(.212,.235,r));
		cavity = (.40+.60*smoothstep(.0,.087,h))*(1.-.42*lip);
		cavity *= .71+.29*smoothstep(.03,.109,abs(local.x)+.069*smoothstep(.13,.214,r));
	} else {
		vec3 p = local;
		if (component==3) p += vec3(0.,.846,-.483);
		if (component==4) p += vec3(0.,.385,.137);
		if (component==5) p += vec3(0.,.315,-.715);
		vec3 n = NORMAL;
		float engine = blocked(vec3(.0,.436,-.117)-p,n,.26);
		float tank = blocked(vec3(.0,.815,-.168)-p,n,.215);
		float tyre = blocked(vec3(.0,.315,.715*sign(p.z))-p,n,.242);
		float seat = blocked(vec3(.0,.782,.341)-p,n,.212);
		float shade = (1.-.65*engine)*(1.-.59*tyre)*(1.-.64*tank)*(1.-.64*seat);
		cavity = max(.17,shade)*(.74+.26*smoothstep(-.89,.28,n.y));
	}
}

float scallop(float phase, float width) {
	float q = abs(fract(phase + 0.5) - 0.5);
	float aa = clamp(fwidth(phase)*0.48,0.005,0.28);
	return (1.-smoothstep(width-aa, width+aa, q))*(1.-smoothstep(0.2,0.58,aa*2.));
}

float grain(vec3 v) {
	vec3 t = fract(v * vec3(0.103,0.097,0.121));
	t += dot(t, t.yzx+33.33);
	return fract((t.x+t.y)*t.z) - 0.5;
}

// Rounded strokes for stamped registration numbers. Distances are measured
// in local plate space to keep edges stable as the plate recedes.
float registration(vec2 uv, int digit) {
	vec2 v = (uv - vec2(.5)) * vec2(1.22,2.);
	int mask = int[](119,36,93,109,46,107,123,37,127,111)[digit];
	int segment = v.y < -.44 ? 0 : (v.y > .44 ? 6 : 3);
	int side = (v.x > 0. ? 2 : 1) + (v.y > 0. ? 3 : 0);
	vec2 f = vec2(abs(v.x),abs(v.y));
	float vy = min(f.y,abs(f.y-.86));
	float vx = abs(f.x-.37);
	float a = length(vec2(max(0.,f.x-.24),vy));
	float b = length(vec2(vx,max(0.,abs(f.y-.43)-.30)));
	float d = min((mask & (1 << segment))!=0 ? a : 1., (mask & (1 << side))!=0 ? b : 1.);
	if (vy<.16 && f.x>.24 && (mask & (1 << segment))!=0 && (mask & (1 << side))!=0) {
		d = min(d,abs(length(vec2(f.x-.24,.13-vy))-.13));
	}
	if (digit==1) {
		d = min(length(vec2(v.x,max(0.,f.y-.86))),length(v-vec2(clamp(v.x,-.16,0.),-.82)));
	}
	float aa = clamp(.45*fwidth(v.x),.012,.15);
	return 1.-smoothstep(.092-aa,.092+aa,d);
}

float ribbon(float d, float width) {
	float aa = min(.022,max(.00045,fwidth(d)*.56));
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

vec3 fuel_paint(vec3 base, vec3 ink, vec3 paper) {
	float z = local.z;
	float y = local.y;
	float x = abs(local.x);
	float sweep = y-.821 + .51*(z+.18)*(z+.18);
	vec3 alloy = vec3(.41,.44,.46);
	vec3 amber = vec3(.84,.38,.046);
	if (model==0 || model==5) {
		float arc = y-.805+.126*sin(6.1*z+.65);
		base = mix(base,paper,ribbon(arc,.021));
		base = mix(base,ink,ribbon(arc-.033,.005));
	} else if (model==6) {
		float line = y-.858+.089*cos(6.*z-.83);
		base = mix(base,ink,smoothstep(-.004,.004,-line));
		base = mix(base,amber,ribbon(line,.005));
		base = mix(base,amber,ribbon(line-.012,.002));
	} else if (model==3) {
		float mask = step(.0,z+.221)*step(.0,y-.792);
		base = mix(base,vec3(.052,.054,.047),mask*.93);
		base = mix(base,amber,ribbon(z+.21,.008));
		base = mix(base,ink,ribbon(z+.24,.012));
	} else if (model==4 || model==13) {
		base = mix(base,paper,ribbon(sweep-.018,.037));
		base = mix(base,amber,ribbon(sweep+.009,.009));
	} else if (model==7 || model==10) {
		base = mix(base,alloy,ribbon(x-.043,.018));
		base = mix(base,ink,ribbon(x-.066,.003));
		base = mix(base,ink,smoothstep(-.005,.005,-sweep));
	} else if (model==9 || model==14) {
		base = mix(base,paper,ribbon(sweep,.021));
		base = mix(base,amber,ribbon(sweep-.027,.008));
	} else if (model==11) {
		base = mix(base,alloy,smoothstep(.0,.02,.861-y));
		base = mix(base,ink,ribbon(y-.866,.005));
	} else if (!police) {
		base = mix(base,paper,ribbon(y-.834-.28*(z+.32),.011));
		base = mix(base,paper,ribbon(y-.858-.28*(z+.32),.004));
	}
	return base;
}

vec3 chin_paint(vec3 base, vec3 ink, vec3 paper) {
	float z = local.z;
	float y = local.y;
	float cut = y-.25+.21*(z+.31);
	float arc = y-.275-1.17*(z+.32)*(z+.32);
	vec3 amber = vec3(.93,.384,.023);
	vec3 silver = vec3(.37,.416,.46);
	vec3 accent = dot(base,vec3(.21,.72,.07))>.60 ? ink : paper;
	if (police) {
		base = mix(base,ink,step(cut,.03));
	} else if (model==5 || model==14) {
		float track = cut+.21*z;
		base = mix(base,ink,step(track,-.037));
		base = mix(base,accent,ribbon(track-.034,.067));
		base = mix(base,amber,ribbon(track-.018,.013));
		base = mix(base,accent,ribbon(track-.126,.008));
	} else if (model==6) {
		float blade = y-.29-.25*cos(7.7*z);
		base = mix(ink,base,smoothstep(.0,.013,blade));
		base = mix(base,silver,ribbon(blade,.034));
		base = mix(base,accent,ribbon(blade-.062,.009));
	} else if (model==7) {
		base = mix(base,ink,step(arc,.009));
		base = mix(base,amber,ribbon(arc-.014,.008));
		base = mix(base,silver,ribbon(arc-.048,.011));
	} else if (model==8 || model==12) {
		float band = y-.31+.17*sin(7.1*z-.76);
		base = mix(base,accent,ribbon(band,.053));
		base = mix(base,model==8 ? vec3(.024,.447,.324) : silver,ribbon(band-.068,.015));
		base = mix(base,ink,ribbon(band+.067,.008));
	} else if (model==9) {
		float slash = cut+z*.54;
		base = mix(base,accent,step(slash,.042));
		base = mix(base,ink,ribbon(slash-.013,.026));
		base = mix(base,amber,ribbon(slash-.052,.011));
	} else if (model==11) {
		base = mix(base,ink,smoothstep(.0,.017,.392-y));
		base = mix(base,silver,ribbon(y-.398,.008));
	} else {
		base = mix(base,ink,step(cut,-.02));
		base = mix(base,accent,ribbon(cut-.003,.012));
	}
	return base;
}

void fragment() {
	vec3 color = albedo;
	float metal = COLOR.a;
	float rough = UV2.x;
	vec3 light = vec3(0.);
	int kind = int(UV2.y + 0.5);
	vec3 ink = vec3(.007,.012,.021);
	vec3 white = vec3(.93,.89,.80);
	vec3 livery = police ? white : paint;
	float edge = pow(1. - clamp(dot(NORMAL,VIEW),0.,1.), 3.);
	if (kind == 1 || kind == 2 || kind == 13 || kind == 18 || kind == 19) {
		color = livery;
		if (kind==1 && component==0 && local.z<-.683 && local.y>.813 && !police) {
			color = nose_paint(local,livery,white,ink);
			if (model==1 && entrant>=0 && local.y>.856) {
				float crown = dot(local.yz-vec2(.911,-.977),vec2(.61,.792));
				color = race_stencil(color,vec2(-local.x,crown)/.085,entrant,white,ink,vec3(.965,.126,.011));
			}
		} else if (model==1 && kind!=1) {
			color = works_paint(local,livery,white,ink,kind);
		} else if (kind == 18) {
			color = fuel_paint(color,ink,white);
		} else if (kind == 19) {
			color = chin_paint(color,ink,white);
		} else if (kind == 2 || kind == 13) {
			float u = UV.x;
			float line = UV.y*.5+.5 - (kind == 13 ? 0.14+u*.52 : .04+.68*u*u);
			if (police) {
				color = mix(white,ink,step(line,.13));
			} else {
				vec3 accent = mix(white,vec3(.89,.39,.018), step(3.,trim));
				line -= smoothstep(.25,.79,u)*(.24-.055*trim);
				float width = .062;
				if (trim==1.) { width = .031; line -= .13*sin(u*4.); }
				if (trim==2.) { width = .103; line += .075; }
				if (trim==3.) { width = .023; line += .16*sin(3.*u); }
				if (trim==4.) { line -= .28*max(0.,.85-u); }
				color = mix(color,ink,1.0 - smoothstep(.026,.035,abs(line+.045)));
				color = mix(color,accent,1.0 - smoothstep(width-.009,width,abs(line-width+.012)));
				color = mix(color,accent,1.0 - smoothstep(.013,.021,abs(line+.115)));
			}
		}
		if (entrant>=0 && (kind==13 || kind==2)) {
			color = number_panel(local,color,kind,entrant,tail_offset,short_cowl,white,ink);
		}
		if (entrant>=0 && kind==(short_cowl ? 18 : 2)) {
			color = maker_mark(local,color,model,short_cowl,ink,white);
		}
		// Pigment sits underneath a separate, smooth clear coat.
		float detail = 1.-smoothstep(.00081,.0047,length(fwidth(local)));
		float flake = grain(local*1170.)*detail;
		float mineral = grain(floor(local*605.))*detail;
		color *= .70 + .079*flake + .05*mineral;
		if (kind == 13) {
			color *= 1.-.24*smoothstep(.57,.9,UV.y);
		}
		metal = .185;
		rough = .244+.04*flake+.031*mineral;
		vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float skyline = smoothstep(-.05,.066,reflected.y)-smoothstep(.066,.17,reflected.y);
		light += (.022+.057*edge)*skyline*vec3(.72,.78,.84);
		CLEARCOAT = .77;
		CLEARCOAT_ROUGHNESS = .154;
	} else if (kind == 3) {
		float x = abs(UV.x);
		float strength = mix(1.,.32,rolling);
		float fine = 1.-smoothstep(.002,.009,length(fwidth(local)));
		float grit = grain(local*810.)*strength*fine;
		float polish = 1.-smoothstep(.13,.75,x);
		float bite;
		if (model==1 || (model>=5 && model<=9)) {
			// Slicks have a burnished centre, rubber pickup on each
			// shoulder and sparse witness holes to check tread depth.
			float witness = length(vec2((x-.61)*.44,fract(UV.y*8.)-.5));
			bite = (1.-smoothstep(.006,.016,witness))*strength;
			float swirl = sin(UV.y*43.982)*.006 + .013*sin(x*31.);
			float rub = scallop((x+swirl)*6.7,.144);
			float scrub = grain(vec3(x*340.,local.yz*12.))*fine;
			float shoulder = smoothstep(.45,.89,x);
			float wear = .10*rub+.32*scrub;
			rough = .59-.145*polish+.091*grit-.22*wear;
			color *= .69+.29*polish+(.18+shoulder*.29)*grit+wear;
			color += vec3(.008,.006,.005)*shoulder*shoulder;
		} else {
			float p = UV.y*(model==4 ? 35. : 23.)+.32*step(0.0,UV.x);
			float phase = p-.61*x-.33*x*x;
			float lane = (x-.083)*1.1;
			float center = scallop(lane,.012);
			float sweep = smoothstep(.07,.17,x);
			float grooves = scallop(phase,.042)*sweep;
			grooves = max(grooves,scallop(phase+.49+.18*x,.042)*smoothstep(.31,.5,x));
			if (model==4) grooves = max(grooves,scallop((x+.03*sin(48.*UV.y))*2.3,.036));
			float rim = (scallop(phase+.043,.021)-scallop(phase-.043,.021))*sweep*strength;
			float wall = scallop(lane+.013,.006)-scallop(lane-.013,.006);
			vec3 axle = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*vec3(1.,0.,0.);
			vec3 around = normalize(cross(axle,NORMAL));
			vec3 across = cross(NORMAL,around)*sign(UV.x);
			NORMAL = normalize(NORMAL+fine*(around*rim*.48+across*(.38*wall-.31*rim)));
			bite = max(grooves*strength,center);
			color *= .76+.32*polish+.23*grit;
			rough = .647-.174*polish+.081*grit;
		}
		color *= 1.-.8*bite;
		rough += .211*bite;
	} else if (kind==4) {
		float r = length(local.yz);
		float band = ribbon(r-.238,.0012)+ribbon(r-.250,.0006);
		float mould = scallop(UV.y*80.,.058)*ribbon(r-.248,.014);
		float fine = (1.-smoothstep(.001,.006,fwidth(r)))*(1.-rolling);
		float dust = grain(local*733.)*fine;
		color *= 1.+.21*band+.19*dust-.31*mould*fine;
		color *= mix(.56,1.06,smoothstep(.214,.239,r));
		float stamp = step(.68,cos(UV.y*12.566))*step(.228,r)*step(r,.237);
		color += stamp*vec3(.027,.024,.021)*scallop(UV.y*132.+r*21.,.26)*fine;
		rough = .618-.119*band+.047*dust;
		if (!police) {
			// Two silk-screened compound marks follow the wheel, not the chassis.
			float u = abs(fract(2.*UV.y+.42)-.5);
			float arc = ribbon(r-.245,.0028)*paint_aa(u-.104);
			float tab = ribbon(r-.241,.006)*ribbon(u-.127,.012);
			float stripes = scallop(u*82.-(r-.238)*71.,.28)*ribbon(r-.242,.006)*ribbon(u-.068,.021);
			color = mix(color,vec3(.68,.59,.29),max(max(arc,tab),stripes)*.77*(1.-rolling));
		}
	} else if (kind == 22 || kind == 23) {
		// A ribbed optical guide over individual emitters. The shoulder
		// catches the sky even when the rider releases the brake.
		float guide = 1.-smoothstep(.40,.96,abs(UV.y));
		float diode = scallop(UV.x*14.,.35);
		float shell = ribbon(abs(UV.y)-.72,.061);
		vec3 led = kind==22 ? vec3(.73,.89,1.) : vec3(1.,.011,.002);
		float intensity = kind==22 ? 2.42 : .437+brake*3.85;
		if (night) {
			float range = smoothstep(7.,36.,-VERTEX.z);
			intensity += kind==22 ? 1.31 : 1.25+range*1.95;
		}
		light = led*intensity*(.23+.64*guide+.35*diode*guide+.22*shell);
		color = led*(.086+.25*shell+.22*guide);
		rough = .136;
		metal = .12;
		CLEARCOAT = .67;
		CLEARCOAT_ROUGHNESS = .15;
	} else if (kind == 7 || kind == 8 || kind == 10) {
		float grooves = scallop(local.x*222.,.19)+scallop(local.y*189.,.22);
		float facets = .79+.19*grooves;
		color *= facets;
		rough = .206-.068*facets;
		if (kind==10) {
			// Amber position lamps on the touring panniers.
			light = vec3(.51,.094,.002)*.22*facets;
		} else {
			light = color*(.1+4.*(kind==7 ? siren : 1.-siren));
		}
	} else if (kind == 9) {
		float r = length(local.yz);
		float row = step(.13,r);
		float t = r - row*.037;
		float drill = max(scallop(UV.y*31.,.098)*scallop((t-.106)*19.,.053),
			scallop(UV.y*31.+.5,.091)*scallop((t-.096)*19.,.052));
		float clear = 1.-smoothstep(.0006,.0032,fwidth(r));
		float score = clear*(.14*sin(2490.*r)+.085*cos(1711.*r));
		color *= (1.-.968*drill*(1.-rolling))*(.94+score);
		metal *= 1.-drill*(1.-rolling);
		rough = .261+score*.31+.39*drill*(1.-rolling);
	} else if (kind == 11) {
		vec3 sky = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		color = mix(vec3(.007,.013,.023),vec3(.061,.113,.15),smoothstep(-.08,.32,sky.y));
		light += vec3(.085,.158,.22)*(.042+.72*edge);
		rough = .096;
		metal = .61;
		CLEARCOAT = .95;
		CLEARCOAT_ROUGHNESS = .098;
	} else if (kind == 12) {
		vec2 v = vec2(UV.x,UV.y);
		color *= .56;
		if (max(abs(v.x),abs(v.y-.5)*2.)>.91) { color *= .62; }
		if (abs(v.x) < .76 && v.y > .26 && v.y < .80) {
			if (abs(v.x) > .115) {
				vec2 uv = vec2((abs(v.x)-.115)*3.1,(v.y-.26)/.54);
				int id = int(number);
				int digit = v.x < 0. ? (uv.x > 1. ? 9 : 5) : (uv.x > 1. ? id%10 : id/10);
				uv.x = fract(uv.x);
				uv.x = v.x < 0. ? 1.-uv.x : uv.x;
				color = mix(color,ink,registration(uv,digit));
			} else if (abs(v.x) < .063 && abs(v.y-.53)<.034) {
				color = ink;
			}
		}
		if (abs(v.x)<.52 && abs(v.y-.14)<.031) { color = vec3(.37,.015,.018); }
		if (v.x>.56 && v.x<.80 && abs(v.y-.876)<.042) { color = vec3(.96,.46,.025); }
	} else if (kind == 14) {
		float fine = 1.-smoothstep(.0013,.0059,length(fwidth(local)));
		vec2 weave = vec2(local.z,local.x+local.y)*vec2(237.,190.);
		float pores = length(fract(weave)-.5);
		float grip = (1.-smoothstep(.103,.263,pores))*fine;
		color *= (.78+.28*grain(local*985.)*fine)*(1.-.72*grip);
		rough = .69+.18*grip;
	} else if (kind == 15) {
		float heat = (1.-smoothstep(.0,.13,UV.y))+smoothstep(.72,.99,UV.y);
		float brushed = grain(local*vec3(19.,127.,1550.))*(1.-smoothstep(.0012,.0062,length(fwidth(local))));
		color *= mix(vec3(1.),vec3(.81,.65,.49),heat)*(.94+.26*brushed);
		// Curved silencer. Darken reflections towards the wheel and end seals.
		vec3 ray = transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float rim = ribbon(UV.y-.064,.004)+ribbon(UV.y-.946,.004);
		color *= (1.-.67*rim) * (.62+.38*smoothstep(-.51,.12,ray.x*sign(local.x)));
		color *= .77+.23*smoothstep(0.,.22,min(UV.y,1.-UV.y));
		rough += -.045+.059*heat;
		float machining = sin(UV.y*649.)*.037*(1.-smoothstep(.0015,.0065,fwidth(UV.y)));
		color *= 1.+machining;
		rough += brushed*.041+machining*.2;
	} else if (kind == 17) {
		vec2 twill = vec2(local.x*.68+local.z,local.y+local.x*.54)*203.;
		float weave = scallop(twill.x+twill.y,.23)-scallop(twill.x-twill.y,.23);
		color *= .72+.41*weave;
		rough = .32+.09*weave;
		CLEARCOAT = .57;
		CLEARCOAT_ROUGHNESS = .235;
	} else if (kind==21) {
		float radius = length(local.yz-vec2(.37,-.091));
		float fine = 1.-smoothstep(.0004,.002,fwidth(radius));
		float turned = .14*cos(2420.*radius)*fine;
		float wet = ribbon(radius-.046,.0011);
		color *= .95+turned-.48*wet;
		rough = .287+.32*turned-.069*wet;
	} else if (kind==20) {
		vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float horizon = smoothstep(-.11,.16,reflection.y+UV.y*.24);
		color = mix(vec3(.037,.044,.048),vec3(.156,.23,.31),horizon);
		color *= .84+.24*(1.-abs(UV.y));
		metal = .69;
		light = color*(.24+.41*horizon);
	}
	// The sky panorama extends below the horizon. Tint downward
	// reflections on polished parts with the darker ground instead.
	vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float grade = smoothstep(-.075,.083,reflection.y);
	float ground = (1.-grade)*smoothstep(.07,.59,metal);
	RADIANCE = vec4(vec3(.065,.06,.053),ground*.98);
	if (metal > .50) {
		float detail = 1.-smoothstep(.0015,.01,length(fwidth(local)));
		float casting = grain(local*1190.)*detail;
		float polish = 1.-smoothstep(.17,.46,rough);
		color *= .91+.147*casting;
		rough += .063*casting;
		float sky = smoothstep(-.18,.24,reflection.y);
		float line = exp(-abs(reflection.y-.12)*(7.+12.*polish));
		float band = .52+.23*sin(reflection.x*5.5)+.25*cos(reflection.z*9.);
		vec3 ambient = mix(vec3(.045,.036,.029),vec3(.13,.19,.23),sky);
		light += color*metal*metal*(ambient+(.37+.42*polish)*line*band);
		light += vec3(.57,.68,.77)*metal*edge*.054;
	}
	AO = cavity;
	AO_LIGHT_AFFECT = .36;
	ALBEDO = color*(.73+.27*cavity);
	METALLIC = metal;
	ROUGHNESS = clamp(rough,.065,1.);
	EMISSION = light;
	SPECULAR = (kind == 12 || kind == 16) ? .015 : .42;
}
