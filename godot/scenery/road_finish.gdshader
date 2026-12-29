shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The paint, glass, metal and light lenses share a single draw call.
// UV stores roughness and metallic. Color alpha controls the lens brightness.
instance uniform float wheel_travel = 0.0;
instance uniform float braking = 0.0;
uniform bool night;
// Pitch, roll, front steering angle and 1 + speed in metres per second.
// Non-vehicle props leave this uniform at zero.
instance uniform vec4 car_motion = vec4(0.0);
varying vec3 pigment;
varying vec3 local;

void vertex() {
	pigment = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4));
	// Only moving spokes use a negative first coordinate. The two values
	// encode the wheel radius and axle position in local space.
	if (UV.x < 0.0) {
		vec2 axle = vec2(-UV.x,UV.y);
		float angle = wheel_travel / axle.x;
		float s = sin(angle);
		float c = cos(angle);
		mat2 spin = mat2(vec2(c,s),vec2(-s,c));
		VERTEX.yz = axle + spin * (VERTEX.yz-axle);
		NORMAL.yz = spin * NORMAL.yz;
		UV = vec2(0.4,0.63);
		// Reduce strobing when the spoke frequency exceeds the display rate.
		pigment = mix(pigment,vec3(0.14),smoothstep(9.0,25.0,car_motion.w)*0.76);
	}
	if (car_motion.w>0.0) {
		if (UV2.x==0.0) {
			// Body movement is small. Its first-order rotation leaves the
			// wheel centres and their contact shadows on the road.
			vec3 tilt = vec3(car_motion.x,0.0,car_motion.y);
			VERTEX += cross(tilt,VERTEX-vec3(0.0,0.48,0.0));
			NORMAL = normalize(NORMAL+cross(tilt,NORMAL));
		} else if (UV2.y<0.0) {
			float s = sin(car_motion.z);
			float c = cos(car_motion.z);
			mat2 turn = mat2(vec2(c,s),vec2(-s,c));
			VERTEX.xz = UV2+turn*(VERTEX.xz-UV2);
			NORMAL.xz = turn*NORMAL.xz;
		}
	}
	local = VERTEX;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = pigment;
	ROUGHNESS = UV.x;
	METALLIC = max(UV.y,0.0);
	EMISSION = pigment * COLOR.a * 4.0;
	// Special surfaces use the negative side of the metallic coordinate.
	if (UV.y < -2.5 || (UV.y < -0.86 && UV.y > -1.5)) {
		float h = clamp(UV.x,0.0,1.0);
		bool side = UV.y < -2.5;
		bool rear = !side && UV.y<-1.13;
		vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float horizon = reflected.y+0.097*sin(reflected.x*9.0)+0.042*sin(reflected.z*26.0);
		vec3 sky = mix(vec3(0.018,0.023,0.019),vec3(0.23,0.362,0.51),smoothstep(0.046,0.28,horizon));
		float facing = clamp(dot(NORMAL,VIEW),0.0,1.0);
		// Project the driver and the head restraints behind the glass rather
		// than attaching the silhouettes to the windscreen.
		vec3 eye = normalize(transpose(mat3(MODEL_MATRIX))*(mat3(INV_VIEW_MATRIX)*VIEW));
		vec2 slope = (side ? eye.zy : eye.xy)/max(0.46,facing);
		float depth = side ? abs(local.x+0.35) : abs(local.z-UV2.y);
		vec2 pos = vec2(side ? local.z : local.x,(h-0.5)*0.51)-slope*min(depth,0.61)*0.75;
		vec2 head = pos-vec2(side ? UV2.y : -0.35,0.052);
		// A connected lower silhouette avoids a floating disc when the
		// driver is seen through the rear glass on a steep gradient.
		vec2 profile = head*vec2(1.16,0.83);
		float jaw = max(length(profile),abs(profile.x-head.y*0.17)-min(head.y,0.0)*0.38);
		float skull = 1.0-smoothstep(0.087,0.109,jaw);
		float neck = (1.0-smoothstep(0.049,0.069,abs(head.x)))*(1.0-smoothstep(-0.082,-0.036,head.y));
		float coat = 1.0-smoothstep(0.145,0.19,length(vec2(head.x*0.81,max(0.0,head.y+0.281))));
		vec2 rest = vec2(side ? pos.x-UV2.y-0.165 : abs(pos.x)-0.35,max(0.0,pos.y+0.042));
		float seat = 1.0-smoothstep(0.092,0.121,length(rest*vec2(0.86,1.05)));
		vec3 inside = vec3(0.019,0.033,0.043)*(0.53+1.27*smoothstep(0.08,0.57,h));
		inside = mix(inside,vec3(0.003,0.005,0.008),max(max(neck,coat),seat));
		float light = smoothstep(-0.107,-0.032,head.y)*(1.0-smoothstep(0.013,0.061,head.y+0.36*head.x));
		vec3 skin = vec3(0.004,0.004,0.006)+(rear ? vec3(0.0) : vec3(0.022,0.013,0.009)*light);
		inside = mix(inside,skin,skull);
		float glass = smoothstep(0.017,0.061,h)*(1.0-smoothstep(0.924,0.973,h));
		float fresnel = 0.073+0.47*pow(1.0-facing,3.4);
		vec3 tint = mix(inside,sky,fresnel);
		if (rear) {
			float wire = smoothstep(0.69,0.993,cos(h*57.0))*(1.0-smoothstep(0.021,0.08,fwidth(h)));
			tint *= 1.0-0.27*wire;
		}
		ALBEDO = mix(vec3(0.004),tint*0.62,glass);
		EMISSION = tint*0.41*glass;
		ROUGHNESS = 0.103;
		METALLIC = 0.13;
	} else if (UV.y < -1.5) {
		float detail = 1.0-smoothstep(0.006,0.029,length(fwidth(local)));
		float lens = 0.85+detail*0.15*sin(local.y*299.0)*sin(local.x*207.0);
		EMISSION = pigment*lens*(COLOR.a*4.0+braking*3.92+(night ? 2.26 : 0.));
		EMISSION += vec3(0.148,0.016,0.003)*braking*pow(max(0.0,dot(NORMAL,VIEW)),4.);
	} else if (car_motion.w>0.0) {
		if (UV.x<0.13 && COLOR.a>0.06 && local.z<-1.0) {
			float ribs = 0.17*cos(local.x*263.0)*(1.0-smoothstep(0.006,0.021,fwidth(local.x)));
			EMISSION *= 0.59+ribs+0.83*pow(max(0.0,dot(NORMAL,VIEW)),9.0);
			if (night) EMISSION *= 3.5;
		} else if (abs(UV.x-0.235)<0.003) {
			float sill = smoothstep(0.12,0.72,local.y);
			ALBEDO *= 0.74+0.26*sill;
			ROUGHNESS = 0.31-0.105*sill;
			float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.2);
			ALBEDO += vec3(0.044,0.053,0.067)*rim*sill;
		}
	}
}
