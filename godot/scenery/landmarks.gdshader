shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Each landmark is one indexed surface. Negative UV.y selects authored
// details (high-rise windows, stratified stone, or the sail assembly).
uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_enable;
uniform float seconds;
varying vec3 local;
varying vec3 face;
varying float address;
varying vec3 tint;

void vertex() {
	if (UV.y < -22.5 && UV.y > -23.5) {
		float span = sin(seconds*.18+MODEL_MATRIX[3].z*.023)*39.;
		VERTEX.xy += vec2(span,span*.108);
	} else if (UV.y < -10.5 && UV.y > -19.5) {
		float phase = .081*seconds;
		mat2 rotation = mat2(vec2(cos(phase),sin(phase)),vec2(-sin(phase),cos(phase)));
		if (UV.y < -11.5) {
			float angle = -UV.y-12.;
			vec2 arm = 19.97*vec2(cos(angle),sin(angle));
			VERTEX.xy += rotation*arm-arm;
		} else {
			VERTEX.xy = rotation*(VERTEX.xy-vec2(0.,22.))+vec2(0.,22.);
			NORMAL.xy = rotation*NORMAL.xy;
		}
	} else if (UV.y < -7.5 && UV.y > -8.5) {
		VERTEX.x += mod(14.*seconds+MODEL_MATRIX[3].z*.12+75.,150.)-75.;
	} else if (UV.y < -6.5 && UV.y > -7.5) {
		float a = .39*seconds + MODEL_MATRIX[3].x;
		mat2 rot = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		VERTEX.xy = rot*(VERTEX.xy-vec2(0.,6.2))+vec2(0.,6.2);
		NORMAL.xy = rot*NORMAL.xy;
	}
	local = VERTEX;
	face = NORMAL;
	address = fract(dot(MODEL_MATRIX[3].xz,vec2(.135,.107)));
	tint = pow((COLOR.rgb+.055)/1.055,vec3(2.4));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = tint;
	EMISSION = tint*COLOR.a*4.;
	ROUGHNESS = UV.x;
	METALLIC = max(0.,UV.y);
	if (UV.y < -25.5) {
		vec2 p = vec2((local.x+local.z)*.076,local.y*.038);
		vec3 granite = texture(stone,p).rgb;
		float seam = texture(stone,p*vec2(2.37,.61)).g;
		float growth = smoothstep(.26,.84,face.y+seam*1.49);
		float forest = max(growth,.89*(1.-smoothstep(10.,19.,local.y+5.*seam)));
		vec3 stone_color = tint*(.56+granite*2.16)*(.68+1.6*seam);
		vec3 woods = vec3(.043,.108,.021)*(.66+2.8*granite.g);
		ALBEDO = mix(stone_color,woods,forest);
	} else if (UV.y < -24.5) {
		float a = atan(local.x,local.z);
		vec3 rock = texture(stone,local.xz*.11).rgb;
		float rim = 1.-smoothstep(5.8,9.3,length(local.xz));
		float stream = cos(a*9.+.41*sin(local.y*.64+a*4.)+1.31*rock.r);
		float open = smoothstep(.82,.986,stream)*smoothstep(-3.,13.,local.y);
		float heat = .5+.5*sin(local.y*1.73+seconds*1.08+5.*rock.g);
		ALBEDO = tint*(.71+rock*1.64);
		EMISSION = vec3(1.,.108+.24*heat,.008)*(rim*2.45+open*(.75+heat*1.41));
	} else if (UV.y < -23.5) {
		vec2 pane = vec2(abs(face.x)>.6 ? local.z : local.x,local.y)/vec2(1.5,2.86);
		vec2 q = abs(fract(pane)-.5);
		vec2 aa = clamp(.49*fwidth(pane),vec2(.005),vec2(.44));
		vec2 glass = 1.-smoothstep(vec2(.467,.403)-aa,vec2(.467,.403)+aa,q);
		float light = fract(sin(dot(floor(pane),vec2(48.24,13.21)))*5932.);
		ALBEDO = mix(vec3(.19,.25,.3),mix(vec3(.021,.089,.146),vec3(.147,.31,.36),light),glass.x*glass.y);
		ROUGHNESS = .28;
		METALLIC = .48;
	} else if (UV.y < -22.5) {
		ROUGHNESS = .34;
		METALLIC = .28;
	} else if (UV.y < -21.5) {
		float heat=.5+.5*sin(local.y*1.8+seconds*1.08+sin(local.x*.44+local.z*.77));
		EMISSION = vec3(1.,.108+.23*heat,.008)*COLOR.a*3.1;
	} else if (UV.y < -20.5) {
		// Recessed glass rooms between the terraces of the pyramid.
		vec2 panel = vec2(abs(face.x)>.61 ? local.z : local.x,local.y-1.72)/vec2(1.18,1.186);
		vec2 edge = abs(fract(panel)-.5);
		vec2 aa = clamp(.52*fwidth(panel),vec2(.005),vec2(.43));
		vec2 pane = 1.-smoothstep(vec2(.428,.338)-aa,vec2(.428,.338)+aa,edge);
		float lit = fract(sin(dot(floor(panel),vec2(43.91,17.32)))*3937.);
		float window = pane.x*pane.y;
		ALBEDO = mix(vec3(.048,.022,.061),vec3(.055,.094,.22),window);
		EMISSION = window*mix(vec3(.11,.05,.17),vec3(.95,.44,.14),smoothstep(.6,.92,lit));
		METALLIC = .57;
	} else if (UV.y < -19.5) {
		vec3 q = normalize(local-vec3(0.,15.,0.));
		float wave = q.y+.31*sin(q.x*4.8+q.z*1.9+seconds*.53);
		float ribbon = .5+.5*cos(wave*12.-seconds*.43);
		vec3 sky = mix(vec3(.023,.075,.39),vec3(.052,.79,.96),ribbon);
		vec3 glow = mix(sky,vec3(1.,.11,.33),smoothstep(.28,.87,.5+.5*sin(q.y*5.+q.x*3.+seconds*.52)));
		float rows = q.y*103.;
		float led = 1.-.29*smoothstep(.33,.49,abs(fract(rows)-.5))*(1.-smoothstep(.13,.59,fwidth(rows)));
		float rim = clamp(dot(VIEW,NORMAL),0.,1.);
		EMISSION = glow*(.76+.58*ribbon)*led*(.56+.44*rim);
		ALBEDO = glow*.29;
	} else if (UV.y < -9.5 && UV.y > -10.5) {
		vec3 sand = texture(stone,local.xz*.072).rgb;
		ALBEDO = tint*(.78+.39*sand.r+.036*sin(local.x*8.+local.z*1.2));
	} else if (UV.y < -8.5 && UV.y > -9.5 && abs(face.y)<.1) {
		vec2 wall = vec2(abs(face.x)>.6 ? local.z : local.x,local.y);
		vec2 unit = (wall-vec2(.22,.49))/vec2(1.93,3.);
		vec2 edge = abs(fract(unit)-.5);
		vec2 aa = clamp(fwidth(unit)*.6,vec2(.004),vec2(.42));
		vec2 pane = 1.-smoothstep(vec2(.34,.28)-aa,vec2(.34,.28)+aa,edge);
		float glass = pane.x*pane.y;
		float shade = fract(sin(dot(floor(unit),vec2(35.26,13.37)))*7521.);
		ALBEDO = mix(tint,vec3(.035,.089,.147)+shade*vec3(.091,.097,.1),glass);
		ROUGHNESS = .75-.54*glass;
	} else if (UV.y < -5.5 && UV.y > -6.5) {
		vec2 uv = vec2(local.x+local.z,local.y);
		vec3 sample_rock = texture(stone,uv*.092).rgb;
		float layer = sin(uv.y*4.2 + 1.9*sample_rock.g + .32*sin(uv.x*.6));
		ALBEDO = tint*(.58+sample_rock*1.37)*(.92+.11*layer);
	} else if (UV.y < -3.5 && UV.y > -5.5 && abs(face.y)<.1) {
		bool resort = UV.y < -4.5;
		vec2 wall = vec2(abs(face.x)>.6 ? local.z : local.x,local.y);
		vec2 room = wall/vec2(resort?1.52:1.21,resort?2.93:2.56);
		vec2 aa = min(vec2(.36),fwidth(room)*.55);
		vec2 cell = floor(room);
		vec2 q = abs(fract(room)-.5);
		vec2 trim = resort?vec2(.376,.324):vec2(.42,.349);
		vec2 pane = 1.-smoothstep(trim-aa,trim+aa,q);
		float hash = fract(sin(dot(cell,vec2(84.64,23.38))+address*36.)*5104.);
		float glow = smoothstep(resort?.34:.58,.92,hash);
		vec3 light = resort ? mix(vec3(.76,.23,.08),vec3(1.,.74,.41),hash)
					   : mix(vec3(.12,.39,1.),vec3(.75,.88,1.),hash);
		float glass = pane.x*pane.y*step(.1,local.y);
		ALBEDO = mix(tint,vec3(.02,.036,.061),glass);
		EMISSION = glass*light*(.039+glow*.96);
		ROUGHNESS = mix(.65,.22,glass);
		METALLIC = glass*.42;
	}
}
