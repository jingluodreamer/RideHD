shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Walls, trim and windows remain in one draw. Negative UV.y values identify
// masonry, wood and stucco. Their courses use local dimensions in metres.
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pigment;
varying vec3 local;
varying vec3 outward;
varying flat float address;

float random_tone(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(0.1031,0.0933,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float joint(float u, float half_width, float aa) {
	return 1.0-smoothstep(max(0.0,half_width-aa),half_width+aa,abs(fract(u+0.5)-0.5));
}

// Project the view through each opening onto its interior walls. Storefronts
// use a wider room so the shelves remain visible from a passing motorcycle.
vec3 interior(vec2 pane, vec2 span, vec2 ray, float seed, float shop_id, bool shop, float lod) {
	vec2 p = (pane-0.5)*span;
	vec2 limit = span*0.5 + vec2(shop ? 2.2 : 0.46,0.46);
	vec2 t = (limit-p*sign(ray))/max(abs(ray),vec2(0.001));
	float depth = shop ? 3.6 : 3.2;
	float z = min(min(t.x,t.y),depth);
	vec2 hit = p + ray*z;
	vec2 wall = vec2(t.x<min(depth,t.y) ? z : hit.x, hit.y+limit.y);
	float edge = smoothstep(0.0,0.7,limit.x-abs(hit.x));
	float lit = smoothstep(0.21,0.57,seed);
	vec3 amber = mix(vec3(0.66,0.82,0.94),vec3(1.0,0.69,0.39),seed);
	vec3 room = amber*(0.021+0.093*lit)*(0.55+0.45*edge);
	if (t.y<min(depth,t.x)) {
		// Ceiling light strips and floor.
		float lamp = joint(hit.x*0.62,0.091,0.031)*joint(z*0.51,0.32,0.056);
		room *= hit.y>0.0 ? 0.89 : 0.23;
		if (hit.y>0.0) room += amber*lamp*lit*lod*0.69;
	} else if (shop) {
		// Book spines, cafe menus or a wood-panelled lobby on the back wall.
		if (shop_id<0.38) {
			vec2 slots = wall*vec2(6.8,2.71);
			float band = smoothstep(0.46,0.52,wall.y)*(1.0-smoothstep(2.18,2.26,wall.y));
			float tin = random_tone(floor(slots)+seed);
			vec3 product = mix(vec3(0.116,0.047,0.021),vec3(0.035,0.080,0.088),step(0.48,tin));
			product = mix(product,vec3(0.197,0.141,0.088),step(0.88,tin));
			float book = step(fract(slots.y),0.29+0.59*fract(10.17*tin))*step(0.14,fract(slots.x));
			vec3 goods = product*(0.38+tin)*book + vec3(0.082,0.076,0.064)*joint(slots.y,0.077,0.072);
			room = mix(room,mix(vec3(0.047,0.036,0.031),goods,lod),band);
		} else if (shop_id<0.74) {
			vec2 board = vec2(abs(fract(wall.x*0.74)-0.5),abs(wall.y-1.85));
			float slat = joint(wall.y*8.7,0.12,0.06)*lod;
			vec3 chalk = vec3(0.018,0.021,0.019)+vec3(0.029,0.027,0.022)*slat;
			room = mix(room,chalk,1.0-smoothstep(0.428,0.46,max(board.x,board.y)));
			room += amber*0.46*joint((wall.y-2.54)*0.29,0.017,0.014)*lod;
		} else {
			float ribs = joint(wall.x*3.1,0.094,0.073);
			room *= vec3(1.1,0.78,0.61)*(1.0-0.47*lod*ribs);
		}
		// A second layer at the counter and pendant lights, clear of the doors.
		vec2 display = p+ray*0.97;
		if (span.x>1.0) {
			float ledge = display.y+0.45+seed*0.19;
			vec3 wood = vec3(0.042,0.022,0.015)+0.013*joint(display.x*3.1,0.36,0.048)*lod;
			room = mix(room,wood,1.0-smoothstep(-0.03,0.018,ledge));
			room += vec3(0.146,0.095,0.065)*(1.0-smoothstep(0.018,0.048,abs(ledge)))*lod;
			float bulb = abs(fract(display.x*0.76+shop_id)-0.5);
			float lamp = display.y-0.77;
			room *= 1.0-lod*0.86*step(0.06,lamp)*step(bulb,0.012);
			float shade = max(abs(lamp),bulb+lamp*0.53);
			room += vec3(1.27,0.71,0.31)*lod*(1.0-smoothstep(0.053,0.089,shade));
		}
	} else {
		float frame = 1.0-smoothstep(0.38,0.42,max(abs(fract(wall.x*0.62)-0.5),abs(wall.y-1.49)*0.59));
		room *= mix(1.0,0.15,frame*lod);
		// Recessed Venetian blinds sit a short distance behind the glazing.
		float shade = 0.09+1.26*fract(seed*11.19);
		vec2 blinds = p+ray*0.113;
		float closed = smoothstep(shade-0.018,shade+0.018,blinds.y/span.y+0.5);
		vec3 fabric = amber*(0.126+0.066*seed-0.059*lod*joint(blinds.y*12.4,0.13,0.16));
		room = mix(room,fabric,closed);
	}
	return room*(0.73+0.27*lit);
}

// The reflected street and skyline move in the opposite direction to
// the room. Suppress distant window grids as they become subpixel.
vec3 reflection(vec2 ray, vec2 wall) {
	vec2 hit = wall + ray*20.0;
	float block = floor(hit.x*0.071);
	float shade = random_tone(vec2(block,1.83));
	float roof = 7.4+shade*17.3;
	vec2 tile = hit*vec2(0.39,0.32);
	float fade = 1.0-smoothstep(0.11,0.77,length(fwidth(tile)));
	float bay = joint(tile.x,0.29,0.056)*joint(tile.y,0.31,0.061);
	vec3 town = mix(vec3(0.193,0.17,0.13),vec3(0.33,0.318,0.285),shade);
	town = mix(town,vec3(0.038,0.076,0.097),mix(0.43,bay,fade));
	town *= 0.51+0.49*smoothstep(-2.2,1.7,hit.y);
	return mix(town,vec3(0.41,0.63,0.84),smoothstep(roof-0.61,roof+1.1,hit.y));
}

void vertex() {
	local = VERTEX;
	address = random_tone(floor(MODEL_MATRIX[3].xz*0.37));
	outward = NORMAL;
	pigment = pow((COLOR.rgb + 0.055) / 1.055,vec3(2.4));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (UV.x<0.0) {
		vec2 pane = UV+vec2(2.0,0.0);
		vec2 span = COLOR.rg*vec2(8.0,4.0);
		vec3 eye = normalize(transpose(mat3(MODEL_MATRIX))*(mat3(INV_VIEW_MATRIX)*VIEW));
		vec3 tangent = cross(vec3(0.0,1.0,0.0),outward);
		float facing = clamp(abs(dot(eye,outward)),0.01,1.0);
		vec2 ray = -vec2(dot(eye,tangent),eye.y)/facing;
		float seed = fract(COLOR.b*2.0+address);
		vec2 wall = vec2(dot(local,tangent),local.y);
		float lod = 1.0-smoothstep(0.043,0.194,length(fwidth(pane)));
		vec3 room = interior(pane,span,ray,seed,address,local.y<3.1 && span.y>2.0,lod);
		vec3 reflected = COLOR.b>=0.5 ? reflection(ray,wall) :
			mix(vec3(0.041,0.062,0.029),vec3(0.37,0.59,0.82),smoothstep(-0.082,0.17,ray.y));
		float fresnel = 0.176+0.63*pow(1.0-facing,3.0);
		vec2 border = min(pane,1.0-pane)*span;
		float ao = 0.59+0.41*smoothstep(0.0,0.078,min(border.x,border.y));
		vec3 glass = mix(room,reflected,fresnel)*ao*vec3(0.84,0.95,1.0);
		ALBEDO = glass*0.34;
		EMISSION = glass*0.63;
		ROUGHNESS = 0.093+0.081*seed;
		SPECULAR = 0.21;
		METALLIC = 0.02;
	} else {
		vec3 base = pigment;
		vec2 uv = abs(outward.x)>0.7 ? local.zy : local.xy;
		if (abs(outward.y)>0.71) uv = local.xz;
		float coarse = texture(wear,uv*0.131+vec2(0.12,0.03)).r-0.62;
		float fine = texture(wear,uv*0.63).r-0.62;
		if (UV.y < -0.5) {
			float fade = 1.0-smoothstep(0.008,0.113,length(fwidth(uv)));
			float grit = coarse*0.83 + fine*1.06;
			float drip = texture(wear,uv*vec2(0.52,0.039)+address).r-0.62;
			float grime = smoothstep(0.001,0.119,drip+coarse*0.39);
			vec3 plaster = mix(vec3(0.84,0.75,0.71),vec3(0.96,1.04,1.09),address);
			base *= plaster*(1.0-0.29*grime);
			if (UV.y > -1.5) {
				// Stagger the mortar joints every other course.
				vec2 grid = uv * vec2(3.92,10.8);
				grid.x += 0.5*mod(floor(grid.y),2.0);
				vec2 aa = max(vec2(0.003),fwidth(uv)*vec2(1.96,5.4));
				float gap = max(joint(grid.x,0.023,aa.x),joint(grid.y,0.054,aa.y));
				float tone = random_tone(floor(grid));
				base *= 0.68+0.36*mix(0.5,tone,fade);
				base = mix(base,vec3(0.253,0.202,0.154),0.61*gap*fade);
				base *= 0.84 + 0.72*grit;
			} else if (UV.y > -2.5) {
				float u = uv.x * 4.66;
				float gap = joint(u,0.037,max(0.01,fwidth(u)*0.5));
				float grain = texture(wear,uv*vec2(1.17,0.138)).r-0.62;
				base *= 0.59 + 0.19 * random_tone(vec2(floor(u),1.0)) + grain;
				base *= (1.0-0.48*gap*fade) * (0.86+grit*0.68);
			} else {
				base *= 0.795+grit;
				float tide = smoothstep(0.34,1.85+1.27*grime,local.y);
				base *= mix(vec3(0.55,0.53,0.51),vec3(1.0),tide);
			}
		} else if (UV.x < 0.15) {
			// Low-frequency differences break up large panes reflecting the sky.
			base *= 0.526 + coarse*0.53;
		} else {
			base *= 0.882 + coarse*0.86 + fine*0.65;
			base *= 0.73+0.27*smoothstep(0.14,0.86,local.y);
		}
		ALBEDO = max(vec3(0.0),base);
		ROUGHNESS = clamp(UV.x+fine*0.071,0.05,1.0);
		METALLIC = max(UV.y,0.0);
		EMISSION = pigment * COLOR.a * 4.0;
	}
}
