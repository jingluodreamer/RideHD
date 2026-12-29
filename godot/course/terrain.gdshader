shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_disabled, fog_disabled;

uniform vec4 samples[85];
uniform vec3 field_color : source_color;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform float hilliness = 1.;
uniform bool coast;
uniform int climate;
varying vec2 ground_uv;
varying float elevation;
varying float track_distance;

float relief(vec2 p) {
	float broad = sin(p.x*.037+p.y*.012) * cos(p.y*.043) + .48*cos(p.x*.019-p.y*.061);
	float detail = sin(dot(p,vec2(.093,.061))) * cos(p.y*.083+p.x*.052);
	return broad*.82 + detail*.17;
}

float hillside(vec2 p, float d, float inland) {
	float skirt = -9.+8.*smoothstep(19.,35.,d);
	float lift = smoothstep(23.,108.,d)*(7.+15.*relief(p)*hilliness);
	float mountain = smoothstep(66.,253.,d)*hilliness*(21.+18.*relief(p*.45));
	// Only cut into the original profile, keeping sightlines clear.
	vec2 cut = vec2(dot(p,vec2(.63,.78)),dot(p,vec2(-.78,.63)));
	float ravine = abs(relief(cut*1.64+vec2(34.,7.)));
	float rise = skirt+lift+mountain-(2.+6.8*ravine)*smoothstep(36.,164.,d);
	// Beyond a spline endpoint the nearest point stays fixed. Taper the
	// terrain there instead of stretching one cell from ridge to seabed.
	if (climate==1 || climate==7 || (climate==5 && inland<0.)) rise = min(rise,-4.);
	if (coast) rise = mix(-68.,rise,smoothstep(0.,max(.5,.61*d),inland));
	return rise;
}

void vertex() {
	vec2 p = VERTEX.xz;
	float d2 = 1e8;
	float h = 0.;
	vec2 edge = vec2(0.);
	vec2 outward = vec2(0.);
	vec2 grade = vec2(0.);
	// Find the closest segment of the simulation spline rather than extruding
	// wide strips that double back at the inside of a hairpin.
	for(int i=0;i<84;i+=2) {
		vec3 a = samples[i].xyz;
		vec3 b = samples[i+2].xyz;
		vec2 line = b.xz-a.xz;
		float t = clamp(dot(p-a.xz,line)/max(.0001,dot(line,line)),0.,1.);
		vec2 v = p-mix(a.xz,b.xz,t);
		float dd = dot(v,v);
		if (dd<d2) {
			d2 = dd;
			h = mix(a.y,b.y,t);
			edge = vec2(-line.y,line.x);
			outward = v;
			grade = line*((b.y-a.y)/max(.0001,dot(line,line)));
		}
	}
	float d = sqrt(d2);
	vec2 axis = edge*inversesqrt(max(.0001,dot(edge,edge)));
	float inland = dot(outward,axis);
	float rise = hillside(p,d,inland);
	// A continuous gradient avoids flat triangles on the rolling grid.
	vec2 delta = outward*(2.25/max(.01,d));
	vec2 slope = vec2(hillside(p+vec2(2.25,0.),d+delta.x,inland+2.25*axis.x),
			hillside(p+vec2(0.,2.25),d+delta.y,inland+2.25*axis.y));
	slope = grade+(slope-rise)/2.25;
	NORMAL = normalize(vec3(-slope.x,1.,-slope.y));
	VERTEX.y = h+rise;
	elevation = VERTEX.y;
	ground_uv = p;
	track_distance = d;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	if(n.y<0.) n = -n;
	vec2 p = ground_uv;
	vec2 across = vec2(dot(p,vec2(.78,.63)),dot(p,vec2(-.63,.78)));
	float herbs = texture(grass,across*.0071).g;
	float thicket = texture(grass,p*.0273).r;
	vec3 field = texture(grass,p*.107).rgb;
	vec2 bed = p*.055 + elevation*vec2(.042,.027);
	vec3 stone = texture(rock,bed).rgb;
	float shade = texture(rock,across*.009).r;
	float steep = 1.-smoothstep(.55,.89,n.y+.14*shade-.17*thicket);
	float grow = smoothstep(26.,75.,track_distance);
	float cover = sin(.121*p.x+.063*p.y)*cos(.112*p.y-.045*p.x);
	float scrub = smoothstep(.37,.56,herbs*.84+thicket*.55-shade*.83+.107*cover);
	vec3 dry = field * field_color * (.92+.55*thicket);
	vec3 green = vec3(.033,.056,.024)*(.47+1.53*thicket+shade*1.35);
	vec3 slope = mix(dry,green,scrub*grow*.92);
	vec3 gravel = stone*vec3(1.03,.99,.94)*(.77+shade*.86);
	vec3 soil = mix(slope,gravel,steep);
	soil *= .69+.7*herbs+.38*shade;
	float warm = smoothstep(.66,.96,field_color.r)*(coast?.21:1.);
	vec3 air = mix(vec3(.31,.405,.482),vec3(.50,.435,.35),warm);
	if (climate == 3) {
		soil = mix(gravel,field_color*(.74+.37*herbs),smoothstep(.4,.76,n.y+shade*.12));
		air = vec3(.55,.68,.8);
	} else if (climate == 4) {
		soil = field_color*(.36+.49*herbs+.32*shade)*mix(1.,.61,steep);
		air = vec3(.78,.47,.28);
	} else if (climate == 1 || climate == 2 || climate==5) {
		if (climate!=2) soil = vec3(.014,.035,.068)*(.37+shade);
		air = climate!=2 ? vec3(.015,.028,.069) : vec3(.32,.094,.15);
	}
	if (climate==10) {
		soil = gravel*vec3(.15,.18,.26);
		air = vec3(.018,.064,.139);
	} else if (climate==7) {
		soil = vec3(.027,.04,.06);
		air = vec3(.067,.101,.16);
	} else if (climate==8) {
		soil = vec3(.79,.55,.29)*(.68+shade);
		air = vec3(.79,.42,.19);
	} else if (climate==9) {
		soil *= vec3(1.8,.73,.56);
		air = vec3(.59,.38,.25);
	}
	float haze = 1.-exp(-.00215*length(VERTEX));
	if (climate==6) {
		air = vec3(.295,.476,.45);
		haze = 1.-exp(-.0083*length(VERTEX));
	}
	ALBEDO = soil*(1.-haze);
	EMISSION = air*haze;
	vec3 detail = vec3(herbs-.31,.0,thicket-.39)*.81;
	NORMAL = mat3(VIEW_MATRIX)*normalize(n+detail);
	ROUGHNESS = .98;
}
