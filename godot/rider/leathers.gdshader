shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://racing_numbers.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.87, 0.055, 0.03);
uniform bool night;
uniform int style = 0;
uniform int character = 0;
const int HERO = 0;
const int CLASSIC = 1;
const int CIRCUIT = 2;
const int DENIM = 3;
const int PATROL = 4;
const vec3 ink = vec3(.006, .009, .014);
const vec3 hide = vec3(.019, .023, .031);
const vec3 graphite = vec3(.061, .069, .084);
const vec3 pearl = vec3(.77, .796, .786);
const vec3 orange = vec3(.98, .132, .009);
const vec3 ochre = vec3(.53, .31, .092);
const vec3 blue = vec3(.034, .078, .131);

// Distances in fabric space. Integrate both edges of narrow piping so
// even a stitch much smaller than one pixel fades rather than flickering.
float fill(float d) {
	float aa = max(.00002, fwidth(d) * .63);
	return 1. - smoothstep(-aa, aa, d);
}

float band(float d, float radius) {
	float aa = max(.00002, fwidth(d) * .64);
	return smoothstep(-aa, aa, d + radius) - smoothstep(-aa, aa, d - radius);
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031, .103, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 uv) {
	vec2 q = floor(uv);
	vec2 f = fract(uv);
	f = f * f * (3. - 2. * f);
	return mix(mix(grain(q), grain(q + vec2(1., 0.)), f.x),
			mix(grain(q + vec2(0., 1.)), grain(q + vec2(1., 1.)), f.x), f.y);
}

// Match the two separate vinyl digits carried on the bike's fairings.
float numerals(vec2 p) {
	int bib = racing_number(character);
	return min(plate_digit(p+vec2(.325,0.), bib/10),plate_digit(p-vec2(.325,0.),bib%10));
}

// A small slanted pair of tabs is repeated on the waist and helmet.
float tabs(vec2 p) {
	p.x -= .37*p.y;
	return max(abs(abs(p.x)-.45)-.32,abs(p.y)-.38);
}

float mesh_dots(vec2 p, float radius) {
	vec2 cell = fract(p) - .5;
	float aa = max(.022, length(fwidth(p)) * .39);
	return (1. - smoothstep(radius-aa, radius+aa, length(cell))) * (1. - smoothstep(.41,.91,aa));
}

float checkers(vec2 p) {
	vec2 a = cos(PI * p);
	vec2 aa = max(vec2(.02), fwidth(p)*1.65);
	vec2 blocks = smoothstep(-aa, aa, a);
	return mix(.5, abs(blocks.x - blocks.y), 1. - smoothstep(.42,1.1,length(fwidth(p))));
}

void fragment() {
	int part = int(UV2.x + .5);
	float angle = abs(UV.x);
	float y = UV.y;
	float x = angle * .17;
	float side = sin(angle);
	float back = cos(angle);
	float scale = part == 10 || part == 7 || part == 21 ? .17 : .076;
	if (part == 29) scale = .016;
	if (part == 27) scale = 1.; // MESH plates carry planar UVs in metres.
	vec2 patch = vec2(UV.x * scale, y);
	float texel = length(fwidth(patch));
	float detail = 1. - smoothstep(.0006, .0038, texel);
	float mid = 1. - smoothstep(.0024, .009, texel);
	vec3 leather = style == CLASSIC ? vec3(.024,.019,.017) : hide;
	vec3 team = max(vec3(.004), paint * .816);
	vec3 accent = style == CLASSIC ? ochre : pearl;
	vec3 glint = style == HERO && character == 0 ? orange : mix(accent, team, .2);
	vec3 color = leather;
	float rough = .46;
	float metal = .018;
	float shine = .354;
	float lacquer = 0.;
	float top_rough = .25;
	float fabric = 0.;
	float knit = 0.;
	float weave = 0.;
	float perforation = 0.;
	float wear = 0.;
	float seams = 0.;
	float trim = 0.;
	float edge_relief = .1;
	float face = clamp(dot(NORMAL, VIEW), 0., 1.);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	if (part == 2 || part == 6) {
		// Hollow wedges wrap from the cheek under each recessed rear vent.
		float crown = side * sqrt(max(.0005, 1. - pow(max(0., y) / .158, 2.)));
		float arc = y + .086 - .029 * side + .028 * smoothstep(1.49,2.8,angle);
		float brow = y - .115 + .046 * crown + .028 * smoothstep(.0,1.2,angle);
		float sweep = y + .065 - .025 * crown - .024 * smoothstep(.3,1.21,angle)
				+ .032 * smoothstep(1.19,2.94,angle);
		float blade = crown - .33 - .17 * smoothstep(.015,.128,y) - .11 * back;
		color = team;
		if (style == HERO || style == CIRCUIT) {
			vec3 base = character == 8 || style == CIRCUIT ? pearl : team;
			vec3 edge = character == 8 || style == CIRCUIT ? team : pearl;
			color = mix(base, ink, fill(min(brow, sweep)));
			color = mix(color, edge, fill(brow - .019) * fill(-brow - .009));
			color = mix(color, team, fill(brow + .014) * fill(-sweep));
			color = mix(color, ink, fill(-blade) * fill(.046-y));
			color = mix(color, edge, band(blade+.051,.055) * fill(.046-y));
			color = mix(color, glint, band(blade-.062,.017) * fill(.065-y));
			// The stripe runs below the side hinge and into the chin vent.
			float chin = smoothstep(1.35,2.21,angle);
			color = mix(color, team, fill(-sweep-.023)*fill(y-.018)*chin);
			color = mix(color, edge, band(sweep,.006+.003*chin));
			color = mix(color, glint, band(sweep+.014+.006*chin,.0029));
			// Small raised decal below the rear exhaust.
			vec2 stamp = vec2(UV.x*.12, y+.027);
			float badge = max(abs(stamp.x)-.044,abs(stamp.y)+.137*abs(stamp.x)-.021);
			color = mix(color, ink, fill(badge));
			color = mix(color, stamp.x<0. ? glint : pearl, fill(tabs(stamp/.033)));
			if (character == 2) {
				color = mix(color, team, fill(y+.035));
			} else if (character == 6) {
				color = mix(color, pearl, band(brow+.032,.007));
			}
		} else if (style == CLASSIC) {
			float rail = y+.025-.038*side;
			color = mix(ink, team, band(rail,.027));
			color = mix(color, ochre, band(abs(rail)-.033,.002));
			if (character == 7) color = mix(color,team,fill(crown-.3));
			else color = mix(color,ochre,band(crown-.132,.014)*fill(.071-y));
		} else if (style == DENIM) {
			color = mix(pearl*vec3(1.,.95,.78), character==5 ? team : vec3(.087,.038,.019), band(y+.01,.036));
			color = mix(color,character==5 ? team : blue,band(crown-.365,.045)*fill(.043-y));
			float graphic = character==5 ? checkers(vec2(UV.x*5.7,y*45.)) : 1.;
			color = mix(color, character==5 ? pearl : ochre, graphic * band(y+.01,character==5 ? .023 : .003));
		} else {
			color = mix(pearl,team,fill(y+.004));
			color = mix(color,ochre,band(y+.005,.005));
		}
		color = mix(color, ink, fill(arc));
		color *= mix(.73,1.,smoothstep(-.09,.09,y));
		if (part == 6) color = mix(color, ink, fill(y-.033));
		rough = .199;
		metal = .15;
		shine = .488;
		lacquer = .7;
		top_rough = .137;
	} else if (part == 3) {
		// A coated polycarbonate screen: dark at the rubber seal and a
		// tinted reflection that changes with viewing angle and the sky.
		float rim = min(min(y+.045,.065-y),.1*(1.665-angle));
		float sky = smoothstep(-.43,.18,ray.y);
		float grazing = pow(1.-face, 2.);
		vec3 film = mix(vec3(.035,.128,.217),vec3(.077,.295,.332),sky);
		if (style == HERO || character == 2 || character == 7) {
			film = mix(vec3(.043,.07,.116),vec3(.043,.22,.361),sky);
			film = mix(film,vec3(.85,.355,.084),smoothstep(.21,.73,ray.y));
		}
		color = mix(film,vec3(.077,.105,.162),grazing);
		color *= .63 + .37 * smoothstep(.003,.013,rim);
		color *= .55 + .45 * smoothstep(-.04,.048,y);
		rough = .094 + .09 * fill(rim-.004);
		metal = .87;
		shine = .61;
		lacquer = .62;
		top_rough = .085;
	} else if (part == 10) {
		// Anatomical panels wrap around the flanks and join the underarm knit.
		float centre = min(x, .53407-x);
		float yoke = y - .355 - .368 * centre;
		float flex = .202 - centre - .032*cos(10.5*y-.9);
		float rib = centre - .129 - .038 * smoothstep(.16,.39,y);
		float chest = .53407-x;
		knit = fill(flex) * fill(y-.451);
		color = mix(leather, team, fill(-yoke-.018));
		color = mix(color, ink, fill(-rib));
		color = mix(color, team, band(rib+.024,.022));
		color = mix(color, accent, band(yoke+.026,.019) * fill(rib-.011));
		color = mix(color, glint, band(yoke+.058,.0038)*fill(rib-.015));
		color = mix(color, ink, knit);
		if (style == CLASSIC) {
			color = mix(leather, graphite*.61, fill(-yoke));
			color = mix(color, team, band(yoke,.014));
			color = mix(color, ochre, band(yoke-.028,.0035));
		} else if (style == CIRCUIT || character==8) {
			color = mix(pearl*.82, team, fill(-yoke-.108));
			color = mix(color, ink, fill(-rib));
			color = mix(color, team, band(rib+.028,.015));
			color = mix(color, pearl, band(yoke-.009,.022));
			color = mix(color, ink, band(yoke+.022,.009));
			if (character==2) color = mix(color, team*.72, fill(yoke+.12) * fill(rib));
		} else if (style == DENIM) {
			color = mix(blue, hide, fill(-rib));
			color = mix(color, character==5 ? team : pearl*.81, fill(-yoke));
			if (character==5) color = mix(color,mix(pearl,ink,checkers(patch*49.)),band(yoke+.024,.021));
			knit = max(knit, .55*fill(yoke));
		} else if (style == PATROL) {
			color = mix(vec3(.012,.025,.061),team,fill(-yoke));
			color = mix(color,mix(team,pearl,checkers(patch*39.)),band(yoke,.028));
		}
		float zip = chest-.013;
		color = mix(color, ink, fill(zip));
		seams = max(max(band(zip-.007,.0011), band(yoke-.007,.0011)), band(rib-.009,.0012));
		trim = max(band(rib,.0021),band(zip,.0019));
		// The lumbar flex section disappears into a dark border at the waist.
		float gusset = max(x - .149,y-.182+.96*x*x);
		color = mix(color,ink,fill(gusset));
		seams = max(seams,band(gusset-.005,.0011));
		float border = abs(yoke+.026)-.019;
		edge_relief = min(abs(border),min(abs(rib), abs(flex)));
		trim = max(trim,band(border,.0015)*fill(rib));
		seams = max(seams,band(border+.004,.00094)*fill(rib));
		float placket = band(zip-.011,.0011);
		seams = max(seams,placket);
		color *= 1.-.42*band(zip,.0046);
		wear = .32+.63*smoothstep(.081,.176,centre);
		fabric = 1.;
		perforation = fill(-yoke-.034)*fill(rib+.007);
	} else if (part == 23) {
		// A contoured aero hump, shaded like the leather wrapped over its core.
		float slope = y-.264+.018*angle;
		float stripe = angle - .78 - .24*smoothstep(.225,.456,y);
		color = mix(leather, team, fill(-stripe));
		color = mix(color, accent, band(stripe-.16,.065));
		color = mix(color, team, fill(slope));
		color = mix(color, ink, fill(.465-y));
		seams = max(band(stripe+.091,.012),band(slope+.012,.0011));
		trim = band(stripe,.024);
		fabric = 1.;
		perforation = .37;
		// UV.x tracks the section angle. Match the superellipse of the outer skin.
		vec2 plate = vec2(sign(UV.x)*pow(max(.00001,side),.80)*.093, y-.357);
		if (style == HERO || character > 0) {
			float mark = max(-back,numerals(plate/vec2(.094,.119)));
			float cut = max(-back,max(abs(plate.y+.07)-.0032,abs(plate.x+.004)-.054));
			float decal = max(fill(mark),fill(cut));
			color = mix(color, glint, fill(cut));
			color = mix(color, pearl, fill(mark));
			perforation *= 1.-decal;
			rough -= decal*.114;
		} else {
			float patch_edge = y-.36-.061*angle;
			color = mix(color, accent, band(patch_edge,.019));
			color = mix(color, team, band(patch_edge+.037,.008));
		}
		edge_relief = min(abs(stripe)*.076,abs(slope));
		trim = max(trim,band(slope,.0017));
		color *= .48+.52*smoothstep(.0,.7,back);
	} else if (part == 11 || part == 12) {
		float d = -y + (part == 12 ? .303 : 0.);
		float seam = d-.101-.049*back;
		float panel = d-.432-.071*back;
		float bicep = d-.189-.028*back;
		knit = smoothstep(.16,.27,d) * (1.-smoothstep(.35,.438,d));
		knit *= mix(.21,1.,smoothstep(.07,.81,-back));
		color = mix(leather, team, fill(seam));
		color = mix(color, accent, band(seam-.035,.023));
		color = mix(color, glint, band(seam-.073,.005));
		color = mix(color, team*.94, fill(panel)*fill(.344-d));
		color = mix(color, pearl, band(panel,.019)*fill(.34-d));
		color = mix(color, ink, fill(.509-d));
		if (style == CLASSIC || style == DENIM) {
			color = style==CLASSIC ? leather : blue*.82;
			color = mix(color, team, band(bicep,.029));
			color = mix(color, ochre, band(bicep+.038,.003));
		} else if (style == CIRCUIT) {
			color = mix(color, pearl*.75, fill(.15-d)*fill(d-.36));
			color = mix(color, ink, band(seam-.064,.013));
		} else if (style == PATROL) {
			color = mix(vec3(.012,.025,.059),team,fill(seam));
			color = mix(color, ochre, band(seam-.007,.007));
		}
		color = mix(color,ink,band(d-.5,.016));
		float piping = min(abs(seam-.012),abs(panel+.025));
		seams = max(band(piping-.004,.0009),band(1.18-angle,.015));
		trim = band(piping,.0019);
		edge_relief = min(piping, abs(seam-.054));
		trim = max(trim,band(seam-.054,.0017));
		seams = max(seams,band(seam-.049,.0011));
		wear = .53 + .55*smoothstep(.117,.291,d);
		fabric = 1.;
		perforation = .85*fill(-seam-.09)*fill(bicep);
	} else if (part == 13) {
		float flank = (angle-1.53)*.087 + .014*sin(10.*y+.52);
		float inset = abs(flank)-.061+.021*smoothstep(.21,.36,-y);
		color = mix(leather, team*.84, fill(inset));
		color = mix(color, accent, band(inset+.011,.005));
		color = mix(color, ink, band(inset,.002));
		if (style == CLASSIC || style==DENIM) {
			color = style==DENIM ? blue : leather;
			color = mix(color,team,band(flank,.0085));
		}
		seams = band(inset-.006,.0011);
		trim = band(inset,.0025);
		knit = smoothstep(.21,.32,-y)*smoothstep(.38,.78,back);
		perforation = fill(inset+.003)*.64;
		wear = .26 + .62*smoothstep(.045,.15,-y);
		edge_relief = abs(inset);
		seams = max(seams,band(inset+.021,.00087));
		fabric = 1.;
	} else if (part == 1 && y > -.08) {
		// Padded leather beneath the shoulder cup. A welt follows its bezel.
		float line = y-.033+.009*cos(2.*angle);
		color = mix(team,leather,fill(-line-.002));
		if (style==CLASSIC) color = mix(color,leather,.52);
		seams = max(band(line+.006,.0008),band(line+.01,.0008));
		trim = band(line,.0016);
		edge_relief = abs(line);
		perforation = .73*fill(line+.013);
		fabric = 1.;
		wear = .23;
	} else if (part == 14 || part == 1) {
		color = mix(ink, graphite*.82, fill(angle-.49));
		color = mix(color, team, band(y+.147,.018));
		color = mix(color, accent, band(y+.174,.005));
		color = mix(color, graphite, band(angle-.58,.018));
		if (part == 1) color = mix(team,ink,fill(abs(y+.211)-.012));
		rough = .386;
		weave = fill(.92-angle);
	} else if (part == 7) {
		float tab = max(x-.078,abs(y-.04)-.018);
		color = mix(ink, hide, fill(tab));
		vec2 stamp = vec2(UV.x*.17, y-.041);
		color = mix(color,stamp.x<0. ? glint : pearl,fill(tabs(stamp/vec2(.042,.026))));
		color = mix(color,graphite,band(x-.067,.0015)*fill(tab));
		seams = band(tab-.002,.0008);
		fabric = 1.;
	} else if (part == 15) {
		color = mix(ink,hide,.32);
		knit = 1.;
		fabric = 1.;
	} else if (part == 16 || part == 25) {
		weave = 1.;
		color = vec3(.021,.026,.031);
		metal = .25;
		rough = .32;
		lacquer = .42;
		top_rough = .208;
	} else if (part == 8 || part == 24 || part == 29) {
		// Frosted titanium contact faces, polished rim and darker fasteners.
		float rim = smoothstep(.004,.013,y);
		color = part == 29 ? vec3(.15,.16,.169) : vec3(.284,.305,.315);
		if (part==24) color *= mix(.76,1.11,rim);
		rough = part==24 ? .24+.161*rim : (part==29 ? .39 : .246);
		metal = .91;
		shine = .54;
	} else if (part == 4 || part == 9 || part == 18) {
		color = part==18 ? ink*.48 : hide*.42;
		rough = part == 4 ? .651 : .462;
	} else if (part == 5 && y > .042) {
		// The central zip has staggered metal teeth recessed under black tape.
		float track = band(side,.43);
		float tooth = .5+.5*cos(y*1350.+sign(UV.x)*1.571)*detail;
		color = mix(hide,graphite*(.61+tooth),track);
		rough = .47-.183*track;
		metal = .72*track;
	} else if (part == 5 || part == 17 || part == 26 || part == 28) {
		color = part==5 ? graphite : (part==26 ? glint*.85 : accent*.77);
		if (part==28) color = mix(hide,pearl,.41);
		rough = .435;
	} else if (part == 19 || part == 20) {
		color = mix(hide,ink,.31);
		if (part == 19) {
			float strap = abs(y+.01)-.008;
			color = mix(color, team*.81,fill(strap));
			seams = band(strap-.003,.0008);
		} else {
			float crease = min(abs(y+.039),abs(y+.074));
			float guard = fill(1.91-angle)*fill(abs(y+.034)-.017);
			color = mix(color,ink*.6,fill(crease-.002));
			color = mix(color,graphite,guard);
			color = mix(color,accent,band(y+.027,.0014)*guard);
			rough = mix(.475,.29,guard);
		}
		fabric = 1.;
	} else if (part == 21) {
		float shell = y+.039-.032*cos(2.*angle);
		float dart = abs(x-.132+.029*cos(14.*y))-.007;
		color = style == DENIM ? blue*.75 : leather;
		color = mix(color,ink,fill(shell));
		color *= 1.-.24*fill(dart);
		seams = max(band(abs(shell)-.004,.0011),band(dart,.0012));
		trim = band(shell,.0018);
		fabric = 1.;
	} else if (part == 22 || part == 27) {
		color = ink*.38;
		if (part==22) {
			color = mix(color, graphite, band(y-.024,.002));
			color = mix(color, hide, band(cos(angle*28.),.18));
		} else {
			vec2 mesh = vec2(UV.x+.5*UV.y, UV.y)*vec2(286.,331.);
			color = mix(vec3(.055,.059,.063), ink*.24,mesh_dots(mesh,.362));
		}
		metal = .37;
		rough = .438;
	} else {
		fabric = 1.;
	}

	// Leather pebbling, stretch ribbing and two-over-two carbon twill.
	// Use the pixel footprint in metres to filter detail before the normal
	// perturbation. Narrow specular ridges otherwise sparkle on distant bikes.
	float height = 0.;
	if (fabric > 0.) {
		float tension = noise(patch * vec2(13.,29.))-.5;
		// Elastic tension pulls fabric away from the edge of each sewn panel.
		float pull = exp(-43.*edge_relief)*wear;
		float fold = 89.*y + 2.57*sin(UV.x*3.+22.*y) + 4.8*tension;
		float short_fold = sin(147.*y + 2.3*cos(3.*UV.x+21.*y) + tension*3. + UV.x*2.);
		float softness = .5 + .5*sin(29.*y - 4.*UV.x + .975);
		float crease = pow(.5+.5*sin(fold),4.)-.248;
		float folds = crease*(.185+.8*wear)*(.53+.96*softness);
		folds += short_fold*(.128*wear+.195*pull)*(.8-softness*.57);
		float relief = noise(patch*vec2(78.,116.))-.5;
		float pores = (noise(patch*623.)-.5)*detail;
		float rib = sin(patch.y*1707. + UV.x*2.)*detail;
		float crosshatch = sin(dot(patch, vec2(1711.,1116.)))*detail;
		vec2 holes = vec2(patch.x+.5*patch.y,patch.y)*158.;
		float pin = perforation*mesh_dots(holes,.146);
		float thread = seams*mix(.245,.119+.78*smoothstep(-.52,.26,cos(dot(patch,vec2(931.,884.)))),detail);
		float welt = trim*.29+(exp(-649.*edge_relief)-.41*exp(-197.*edge_relief))*wear;
		color = mix(color, leather*.66, knit*.53);
		color *= .948 + folds*.226 + tension*.202 + relief*.181*mid + pores*.27;
		color *= 1. - welt*.58 - pull*.075;
		color *= 1. + knit*(.152*rib + .124*crosshatch) - pin*.63 - trim*.4;
		color = mix(color, mix(color*.48, pearl, .32),thread);
		float nap = pow(1.-face,4.)*knit;
		color += vec3(.036,.041,.044)*nap;
		height = (.00191*folds + .00036*relief*mid + .000177*pores)*(1.-.74*knit);
		height += .00057*thread - .00056*trim - .00078*welt - .00027*pin + .00012*rib*knit;
		rough += .084*folds + .144*pores + .105*relief*mid + .217*knit + .081*pin;
		shine += .064-.11*knit;
	} else if (weave > 0.) {
		vec2 twill = mat2(vec2(.8,.6),vec2(-.6,.8))*patch*216.;
		float over = cos(PI*(floor(twill.x)-floor(twill.y)+.45)*.5);
		vec2 bundles = sin(PI*fract(twill));
		float strand = mix(bundles.x,bundles.y,step(0.,over));
		float threads = (strand*(.74+over*.49)-.5)*detail*weave;
		color *= 1.+threads*.82;
		height = .00019*threads;
		rough += threads*.091;
	} else if (part==24) {
		float brushing = noise(patch*vec2(57.,831.))-.5;
		rough += .11*brushing*detail;
		color *= 1. + .18*brushing*detail;
	}
	// Derivative-based gradient on the skinned surface, independent of the
	// rest-pose tangent frame. Bound the slope at cap seams and silhouettes.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 across = cross(dy, NORMAL);
	vec3 along = cross(NORMAL, dx);
	float det = dot(dx, across);
	vec3 slope = (dFdx(height)*across+dFdy(height)*along)*sign(det)/max(abs(det),.00000016);
	slope *= inversesqrt(1.+dot(slope,slope)*8.);
	NORMAL = normalize(NORMAL-slope*(1.-smoothstep(.004,.014,texel)));
	// The metallic shield uses the scene reflection above the horizon and
	// the darker track below it. The shell's clear layer is less reflective.
	float gloss = float(part==2 || part==3 || part==6 || part==24 || part==25);
	float pavement = 1.-smoothstep(-.18,.08,ray.y);
	RADIANCE = vec4(part == 3 ? vec3(.18,.21,.24) : vec3(.088,.078,.07),gloss*pavement*.88);
	ALBEDO = color*UV2.y;
	if (night) {
		float rim_light = 1.-clamp(dot(NORMAL, VIEW),0.,1.);
		EMISSION = ALBEDO*.122 + vec3(.046,.096,.177)*rim_light*rim_light;
	}
	ROUGHNESS = clamp(rough,.055,.90);
	CLEARCOAT = lacquer;
	CLEARCOAT_ROUGHNESS = top_rough;
	METALLIC = metal;
	SPECULAR = shine;
}
