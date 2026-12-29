shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// UV2 carries the Cloth index and local occlusion from street_mesh.gd.
uniform vec3 skin : source_color;
uniform vec3 hair : source_color;
uniform vec3 top : source_color;
uniform vec3 pants : source_color;
uniform vec3 trim : source_color;
uniform int look = 0;
uniform float blink = 1.;
uniform float gaze = 0.;
const vec3 dark = vec3(.012, .015, .023);
const vec3 cream = vec3(.84, .80, .69);

float inside(float d) {
	float edge = max(.00015, fwidth(d) * .6);
	return 1. - smoothstep(-edge, edge, d);
}

float grain(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(.1031,.11369,.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float spot(vec2 p, vec2 radius) {
	vec2 q = p/radius;
	return 1. - smoothstep(.02, 1., dot(q,q));
}

vec3 complexion(vec2 coord, float detail) {
	float pores = grain(floor(coord * 760.));
	float variation = sin(coord.x * 191. + sin(coord.y * 472.)) * cos(213. * coord.y);
	float tone = .36*sin(93.*coord.y+sin(187.*coord.x))+.39*cos(112.*coord.x+sin(216.*coord.y));
	return skin * vec3(.85,.91,.96) * (.83 + .049*tone + detail * (.034 * variation + .095 * (pores - .5)));
}

void fragment() {
	float a = abs(UV.x);
	float y = UV.y;
	float x = (PI - a) * .173;
	int cloth = int(UV2.x + .5);
	float rough = .74;
	float metal = 0.;
	float height = 0.;
	float pixel = max(fwidth(y), fwidth(UV.x) * .075);
	float detail = 1. - smoothstep(.0008, .0031, pixel);
	float mid = 1. - smoothstep(.005, .019, pixel);
	vec3 base = dark;
	if (cloth <= 1 || cloth == 15 || cloth == 16) {
		base = complexion(UV * vec2(.08,1.), detail);
		rough = .63;
		if (cloth == 1) {
			// The mesh and paint share eye spacing and lip heights.
			float dx = (PI - a) * .079;
			vec2 p = vec2(dx, y);
			float ex = dx - .032;
			float ey = y - .012 - .084 * ex;
			vec2 eye = vec2(ex,ey);
			float orbit = spot(eye - vec2(.002,.003),vec2(.035,.028));
			float inner = spot(eye + vec2(.016,.001),vec2(.009,.021));
			float cheeks = spot(p - vec2(.048,-.017),vec2(.033,.03));
			base *= vec3(1.04,.86,.81) + vec3(.07,.08,.08) * smoothstep(-.088,.009,y);
			base *= 1. - .22 * orbit - .17 * inner;
			base *= mix(vec3(1.),vec3(1.08,.94,.89),cheeks);
			base *= 1. - .16 * spot(p - vec2(.068,.022),vec2(.016,.031));
			float brow_curve = y - .032 - .0015 * sin(74.*ex) + 8.7 * ex * ex;
			float brow = max(abs(brow_curve) - .0032 + .084 * ex, abs(ex - .002) - .021);
			float hairs = .82 + .14 * detail * sin(3450. * dx - 1206. * y);
			base = mix(base, hair * .47, hairs * (1. - smoothstep(-.0016,.0018,brow)));
			// Upper eyelid, pale lower waterline, iris and corneal glint.
			float curve = max(0.,1. - pow(abs(ex) * 65., 1.72));
			float upper = .0054 * curve * blink;
			float lower = .0036 * curve * blink;
			float lid = max(max(ey - upper,-ey - lower),abs(ex) - .0158);
			float crease = abs(ey - .0078 + ex * ex * 14.) - .0007;
			base *= 1. - .27 * inside(max(crease,abs(ex)-.014)) * mid;
			base *= 1. - .14 * spot(eye + vec2(-.001,.008),vec2(.017,.0045));
			base = mix(base, skin * vec3(.74,.39,.38), inside(lid - .0015));
			float lashes = max(abs(ey - upper) - .00092, abs(ex) - .016);
			base = mix(base, hair * .25, inside(lashes));
			float aperture = inside(lid) * smoothstep(.04,.28,blink);
			vec2 iris_uv = eye - vec2(-.0004 + sign(UV.x) * gaze, .0008);
			float iris = length(iris_uv);
			vec3 sclera = vec3(.313,.271,.238) * (1. - .48 * smoothstep(.008,.017,abs(ex)));
			vec3 pigment = mix(vec3(.035,.016,.006), vec3(.14,.08,.048), skin.g);
			pigment *= .72 + .27 * sin(atan(iris_uv.y,iris_uv.x + 1e-7) * 25.) * detail;
			vec3 eye_color = mix(sclera, dark * .4, inside(iris - .006));
			eye_color = mix(eye_color, pigment, inside(iris - .0052));
			eye_color = mix(eye_color, dark * .12, inside(iris - .0028));
			eye_color *= 1. - .45 * smoothstep(.001,.005,ey);
			float glint = length(iris_uv - vec2(.0017 * sign(UV.x),.0018));
			eye_color = mix(eye_color, cream, mid * inside(glint - .00094));
			base = mix(base,eye_color,aperture);
			// Nasal cartilage, philtrum, cupid's bow and lower-lip highlight.
			base *= 1. - .28 * spot(p - vec2(.008,-.024),vec2(.016,.006));
			base *= mix(vec3(1.),vec3(1.06,.91,.89),spot(p-vec2(0.,-.021),vec2(.019,.017)));
			float nostril = spot(p - vec2(.009,-.023),vec2(.0039,.0021));
			base = mix(base,skin * vec3(.17,.058,.05),nostril);
			float lip_y = y + .048 + .0008 * cos(dx * 244.) - 3.1 * dx * dx;
			float lips = max(abs(lip_y) - .0063 + 7.7 * dx * dx, dx - .024);
			float line = max(abs(lip_y + .0005) - .00096, dx - .024);
			vec3 lip = skin * mix(vec3(.91,.49,.5), vec3(.59,.3,.31),smoothstep(-.002,.004,lip_y));
			base = mix(base,lip,1. - smoothstep(-.0013,.001,lips));
			float split = inside(line);
			if (look == 4) split *= .72*(1.-smoothstep(.017,.025,dx));
			base = mix(base,skin * vec3(.17,.066,.061),split);
			base *= 1. - .21 * spot(p + vec2(0.,.061),vec2(.018,.005));
			base *= 1. - .23 * spot(p - vec2(.023,-.047),vec2(.005,.006));
			float temple = max(.095 - dx + .008*sin(128.*y), -.007-y + .42*(dx-.107));
			base = mix(base, hair * .7, 1. - smoothstep(-.001,.002,temple));
			if (look == 4) {
				// Short, angled stubble with a clean line below the cheekbone.
				float jaw = y + .065 - .64 * dx + .003 * sin(dx * 61.);
				float moustache = max(abs(y + .039 - .002 * cos(dx * 132.)) - .007, dx-.028);
				float beard = max(min(jaw,moustache),.001 - lips);
				beard = max(beard,.009 - length((p - vec2(.009,-.056)) * vec2(.67,1.35)));
				vec2 stubble = p * vec2(1680.,624.);
				stubble.x += stubble.y*.63 + sin(stubble.y*.26)*.77;
				float density = .78 + .12*detail*(grain(floor(stubble))-.5);
				base = mix(base, hair*.42, density * (1.-smoothstep(-.006,.008,beard)));
			} else if (look == 0 || look == 2) {
				float jaw = y + .057 - .57 * dx + .004 * cos(dx * 70.);
				float moustache = max(abs(y + .039 - .002 * cos(dx * 211.)) - .006, dx-.026);
				float beard = max(min(jaw,moustache),.001 - lips);
				float density = .24 * (1. - smoothstep(-.006,.008,beard));
				density *= .82 + .56 * detail * (grain(floor(p * vec2(953.,590.))) - .5);
				base = mix(base, hair * .42, clamp(density,0.,1.));
			}
			if (look == 2 || look == 4) base *= 1. - .34*smoothstep(.004,.053,y);
			if (look == 4) {
				// Contact from the lower rims and a sun-worn cheek.
				float glasses = spot(p-vec2(.036,-.008),vec2(.043,.015));
				float shade = spot(p-vec2(.068,-.04),vec2(.03,.033));
				base *= (1.-.31*glasses-.18*shade)*mix(vec3(1.),vec3(1.06,.91,.86),cheeks);
				float fold = abs(dx - .017 + .49*(y+.024));
				float crease = spot(p - vec2(.021,-.033),vec2(.012,.017)) * (1.-smoothstep(.0,.0047,fold));
				base *= 1.-.14*crease;
				height -= .00028 * crease * mid;
				base *= 1.-.16*spot(p - vec2(.019,-.068),vec2(.034,.009));
				base *= 1.-.23*spot(p - vec2(.007,-.024),vec2(.013,.004));
			}
			rough = .64 - .18 * aperture - .15 * inside(lips);
		} else if (cloth == 15 || cloth == 16) {
			float knuckle = 1. - smoothstep(.0,.015,abs(y+.075));
			base *= mix(vec3(.84,.77,.74),vec3(.93,.73,.66),knuckle);
			if (cloth == 16) {
				float joint = min(abs(y+.108),abs(y+.13));
				base *= 1. - .18 * mid * inside(joint-.0015);
				float nail = max(abs(y+.145) - .006, (a - .61)*.009);
				base = mix(base,skin * vec3(.95,.77,.71),mid * inside(nail));
			}
		} else {
			if (look == 4) {
				float shade = spot(vec2(y+.155,0.),vec2(.032,1.));
				base *= vec3(.92,.86,.84) * (1.-.33*shade);
				float muscle = sin(a*3.+y*8.)*sin(y*12.);
				height += .0026*mid*muscle;
			}
			base *= vec3(.87,.79,.74) * (1. - .23 * smoothstep(.522,.589,y));
			base *= 1. - .13 * spot(vec2(y+.156,0.),vec2(.02,1.));
		}
	} else if (cloth == 2) {
		float flow = UV.x + .24 * sin(9.*y + UV.x * .55) + .073*cos(27.*y-2.*UV.x);
		float lock = sin(flow * 23. + 3. * cos(flow * 4.));
		float fine = sin(283. * flow + sin(42. * flow) * 5.) * detail;
		base = hair * (.89 + .14 * lock + .127 * fine + .067 * sin(flow*11.));
		height = .000095 * lock + .000023 * fine;
		rough = .65 + .079 * lock;
	} else if (cloth == 3 || cloth == 14 || cloth == 4) {
		bool sleeve = cloth == 14;
		float front = min(x, PI * .173 - x);
		float fold = 44.*y + 3.1*sin(2.*UV.x - 11.*y) + sin(UV.x*7. + 9.*y);
		float ridge = sin(fold) + .35*sin(2.31*fold + 1.4);
		float gather = cloth == 3 ? .34 + .66 * (1.-smoothstep(.067,.257,y)) : .7;
		float thread = cos(2540.*y + 321.*a) * cos(671.*a - 745.*y);
		float coarse = mid * gather;
		height = .00192 * ridge * coarse + .000062 * thread * detail;
		base = top;
		rough = .85;
		if (cloth == 4) {
			base = pants;
			float seam = abs(a - 1.58 + .048 * sin(y * 9.)) * .08;
			base *= 1. - inside(seam - .005) * .28;
			base = mix(base, cream * .28, inside(abs(seam-.006)-.00085)*.6*mid);
			height -= .0012 * inside(seam - .004) * mid;
			if (look == 0 || look == 3) base = mix(base,skin * vec3(.73,.66,.62),inside(y + .304));
		} else if (sleeve) {
			if (look == 4) base = trim;
			float cuff = abs(y + .142);
			base = mix(base, (look == 4 ? top * .76 : base * .52), inside(cuff-.003));
			float stitch = min(abs(y+.151),abs(y+.136));
			base = mix(base,cream*.62, .58 * mid * inside(stitch-.00086));
			height += .0014 * mid * inside(cuff - .005);
		} else if (look == 4) {
			float strap = abs(front - .109 + .084 * (y - .33)) - .019;
			float hem = min(abs(y - .118), abs(y - .176)) - .017;
			float reflector = min(hem, strap);
			float mesh = sin(953.*x + 777.*y) * sin(953.*x - 777.*y);
			float hemline = min(abs(y-.025),abs(front-.167));
			float stretch = sin(y*113.+UV.x*6.+4.*sin(4.*a+y*9.));
			float drape = sin(y*91.-a*8.+sin(y*42.+UV.x*3.));
			float crease = .47*stretch+.53*drape;
			base *= .82 + .17 * detail * mesh + .11 * crease;
			height += .00137 * crease * mid;
			base = mix(base,vec3(.68,.66,.056),inside(reflector - .005));
			base = mix(base,vec3(.35,.37,.36)*(1.+.12*crease),inside(reflector));
			base *= 1. - .32 * mid * inside(abs(reflector + .003)-.0009);
			base = mix(base,trim,inside(max(.164 - front, .208 - y)));
			base = mix(base,trim * .65,inside(x - .009));
			base = mix(base,trim,inside(y - .018));
			base *= 1.-.28*inside(hemline-.002)*mid;
			height += .0017 * inside(reflector - .005) * mid;
			rough = mix(rough,.41,inside(reflector));
		} else if (look == 2) {
			float seam = min(abs(y - .405),abs(front - .125)) - .0015;
			base = mix(base,cream * .46,inside(seam));
			float pocket = max(abs(x - .077) - .041,abs(y - .333) - .044);
			base = mix(base,top * .71,inside(pocket));
			base = mix(base,cream * .39,inside(abs(pocket)-.0012));
			base *= 1. - .19 * inside(max(abs(y-.355)-.003,abs(x-.077)-.046));
			height += .004 * inside(pocket) * mid;
		} else if (look == 1) {
			float stripe = y - .33 - .52 * front;
			base = mix(base,trim,inside(-stripe));
			base = mix(base,cream,inside(abs(stripe+.028)-.012));
		} else {
			float stripe = y - .378 - .15 * x;
			if (look == 0) {
				base = mix(base,cream,inside(max(abs(stripe)-.019,x-.113)));
				base = mix(base,trim,inside(max(abs(stripe+.04)-.008,x-.09)));
			} else {
				base = mix(base,cream,inside(abs(stripe)-.024));
				base = mix(base,trim,inside(front-.13));
			}
		}
		base *= 1. + .103 * coarse * ridge + .071 * detail * thread;
	} else if (cloth == 5) {
		base = trim * (.94 + .094 * detail * sin(UV.x * 119.));
	} else if (look == 4 && (cloth == 6 || cloth == 7)) {
		// Dark, high-ankle safety boots with rubber toe caps and a stitched welt.
		base = (cloth == 6 ? dark*.47 : trim*.74);
		if (cloth == 6) {
			base *= 1. - .37*inside(abs(y+.058)-.002);
			base = mix(base,cream*.29,inside(abs(y+.052)-.002));
		} else {
			float tip = y + .013 + .052*(PI-a);
			base = mix(base,dark*.53,inside(tip));
			base *= 1. - .45*inside(abs(tip)-.002);
			float lace = max(abs(sin(y*217.+.87*sin(5.*a)))-.45,1.54*(2.52-a));
			base = mix(base,vec3(.05,.047,.043),inside(lace)*inside(-y-.012));
			height = .0018 * mid * inside(lace);
		}
		rough = .57;
	} else if (cloth == 6) {
		base = cream * .64;
		base *= 1. - .37*inside(abs(y+.065)-.0016);
	} else if (cloth == 7) {
		base = dark;
		base = mix(base,trim,inside(abs(y + .051) - .033));
		base = mix(base,cream,inside(abs(y + .025 - .018 * sin(a)) - .004));
		base = mix(base,top * .76,inside(max(.017-a*.04,abs(y+.04)-.004)));
		rough = .55;
	} else if (cloth == 8) {
		base = mix(vec3(.012,.046,.065),vec3(.027,.098,.157),smoothstep(-.005,.029,y));
		base *= 1. - .64 * inside(abs(y+.007)-.001);
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		base *= .43+.65*smoothstep(-.12,.21,ray.y);
		base += vec3(.068,.123,.16)*exp(-15.*abs(ray.y-.16));
		metal = .76;
		rough = .116;
		if (look == 4) {
			// Copper mirror coating. Sky and asphalt follow the camera as he turns.
			float skyline = smoothstep(-.15,.14,ray.y);
			base = mix(vec3(.028,.018,.014),vec3(.36,.109,.026),skyline);
			base += vec3(.18,.09,.04) * exp(-15.*abs(ray.y-.08));
			EMISSION = vec3(.094,.036,.011)*smoothstep(-.74,.39,ray.y) *
					(1.-smoothstep(.021,.034,y)) + vec3(.032,.021,.014)*exp(-11.*abs(ray.y-.06));
			base *= 1.-.34*smoothstep(.009,.029,y);
			metal = .81;
			rough = .144;
		}
	} else if (cloth == 9) {
		base = mix(dark,vec3(.32,.33,.3),.5 + .35 * mid * cos(y*1930.));
		metal = .76;
		rough = .35;
	} else if (cloth == 10) {
		float ear = spot(vec2((a - 1.45)*.014, y+.002),vec2(.012,.022));
		base = skin * vec3(.87,.65,.61) * (1. - .43 * ear);
		if (look == 4) {
			vec2 bowl = vec2((a-1.56)*.014+y*.18,y-.001);
			float rim = length(bowl * vec2(1.62,1.));
			float canal = spot(bowl-vec2(.003,-.004), vec2(.004,.009));
			float fold = spot(bowl+vec2(.001,-.004), vec2(.008,.015));
			base *= (1.-.41*canal-.24*fold) * vec3(.92,.81,.74);
			height = mid * (.00089*(1.-smoothstep(.0,.005,abs(rim-.019))) - .0021*fold);
		}
		rough = .64;
	} else if (cloth == 11 || cloth == 12) {
		base = trim * (.85 + .12 * detail * sin(1067.*y - 129.*a));
		if (cloth == 11) {
			float panel = abs(sin(3. * a)) * .032;
			float vent = length(vec2((a - 2.61)*.087, y - .112));
			base *= 1. - .48 * inside(panel - .002);
			base = mix(base,cream * .28,mid * inside(abs(panel-.0035)-.00055));
			base = mix(base,dark*.15,inside(vent-.003));
			height = -.00068 * mid * inside(panel-.002);
			vec2 badge = vec2((PI-a)*.098, y - .084);
			float patch = max(badge.x - .029, abs(badge.y) - .018);
			float check = mod(floor(badge.x * 111.) + floor(badge.y * 111.), 2.);
			if (look == 4) {
				// The front patch covers the panel seam. Filter checks at race distance.
				vec2 tile = badge*111.;
				vec2 wave = vec2(cos(tile.x*PI),sin(tile.y*PI));
				vec2 band = max(vec2(.14),fwidth(tile)*2.2);
				vec2 grid = smoothstep(-band,band,wave);
				check = mix(.5,.5-.5*(grid.x*2.-1.)*(grid.y*2.-1.),mid);
				height = mix(height,.00081*mid,inside(patch-.002));
			}
			base = mix(base,top,inside(patch-.002));
			base = mix(base,mix(dark,cream,check),inside(patch));
		} else {
			base = mix(base,top*.68,inside(abs(y+.001)-.0014));
		}
		rough = .85;
	} else if (cloth == 13) {
		base = vec3(.012,.013,.016);
		metal = .24;
		rough = .24;
	} else if (cloth == 17) {
		float speaker = max(abs(y-.016)-.019,.019-a*.011);
		base = mix(dark,vec3(.041),inside(speaker));
		base *= 1. - .66 * inside(speaker) * mid * inside(abs(sin(y*751.))-.42);
		base = mix(base,vec3(.54,.047,.004),inside(abs(y+.026)-.004));
		rough = .46;
	} else if (cloth == 19) {
		float flap = 1.-inside(y-.029);
		float lip = abs(y-.031);
		float piping = min(abs(y-.038),abs(y+.042));
		float joins = min(piping,abs(a-2.4)*.049);
		float weave = sin(146.*a+1782.*y)*sin(96.*a-1345.*y);
		base = mix(pants*1.2,trim*1.28,flap);
		base *= .95 + .16*detail*weave + .11*sin(5.*a+31.*y);
		base *= 1.-.41*inside(lip-.003);
		base = mix(base,cream*.29,.72*mid*inside(joins-.0008));
		float snap = length(vec2((PI-a)*.071,y-.045));
		base = mix(base,dark*.43,inside(snap-.007));
		base = mix(base,vec3(.26),inside(snap-.004));
		metal = .76 * inside(snap-.005);
		rough = .81-metal*.59;
		height = mid*(.0013*flap-.0009*inside(lip-.003)+.0015*inside(snap-.006));
	} else if (cloth == 20) {
		base = trim*.49;
		base = mix(base,top*.63,inside(abs(y+.236)-.002));
		base *= 1.+.22*mid*cos(72.*a);
		rough = .51;
	} else if (cloth == 21) {
		float buckle = max(x-.038, abs(y+.026)-.014);
		float edge = inside(abs(buckle)-.003);
		base = mix(dark*.59,pants,inside(abs(x-.098)-.012));
		base = mix(base,vec3(.24,.23,.2),edge);
		metal = .84*edge;
		rough = .58-.24*edge;
		height = mid*.0016*edge;
	}
	// Perturb the surface in view space. No extra mesh, texture or draw pass.
	vec3 u = dFdx(VERTEX);
	vec3 v = dFdy(VERTEX);
	vec3 dx = cross(v,NORMAL);
	vec3 dy = cross(NORMAL,u);
	float det = dot(u,dx);
	vec3 slope = dFdx(height)*dx + dFdy(height)*dy;
	NORMAL = normalize(NORMAL - sign(det)*slope/max(1e-8,abs(det)));
	ALBEDO = base * UV2.y;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = (cloth <= 1 || cloth == 10 || cloth == 15 || cloth == 16) ? .18 : .47;
}
