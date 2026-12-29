shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform sampler2D surface_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec4 particle;

void vertex() {
	// Type, normalized age, contact intensity and a per-particle variation.
	particle = INSTANCE_CUSTOM;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1137,.1365));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i), hash(i+vec2(1.,0.)), f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void fragment() {
	int kind = int(particle.x+.5);
	float t = particle.y;
	float seed = particle.w;
	vec2 v = UV*2.-1.;
	float alpha = particle.z;
	vec3 color = vec3(0.);
	vec3 heat = vec3(0.);
	if (kind <= 1) {
		// Screen-facing smoke expands while the internal eddies shear and rise.
		vec2 q = v*1.43 + vec2(seed*73.1,seed*35.-t*.61);
		float cloud = noise(q)*.60+noise(q*2.86+t*.89)*.29+noise(q*6.5-t)*.11;
		float edge = 1.-smoothstep(.08,.97,length(v)+(.53-cloud)*.38);
		float depth = textureLod(surface_depth,SCREEN_UV,0.).r;
		vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1.,depth,1.);
		float gap = -scene.z/max(.00001,scene.w) + VERTEX.z;
		edge *= smoothstep(0.,.21,gap);
		alpha *= edge*(.32+cloud*.92)*(1.-smoothstep(.04,1.,t));
		color = kind == 0 ? mix(vec3(.21,.132,.082),vec3(.58,.455,.285),cloud)
			: mix(vec3(.21,.226,.255),vec3(.75,.76,.78),cloud);
	} else if (kind == 2) {
		float cut = max(abs(v.x+.3*v.y),abs(v.y-.27*v.x));
		alpha *= (1.-smoothstep(.61,.95,cut))*(1.-smoothstep(.39,1.,t));
		color = mix(vec3(.049,.03,.012),vec3(.27,.172,.094),seed);
	} else if (kind == 3) {
		float core = 1.-smoothstep(.0,.52,abs(v.x));
		float spark = 1.-smoothstep(.16,1.,abs(v.x)+v.y*v.y*.75);
		alpha *= spark*(1.-smoothstep(.21,1.,t));
		heat = mix(vec3(4.1,.61,.062),vec3(5.2,2.65,.74),core*(1.-t))*(1.-.86*t);
	} else {
		float r = abs(v.x);
		float tyre = 1.-smoothstep(.55,.99,r);
		float strip = .79+.17*sin(18.*v.x)+.13*hash(floor(UV*vec2(35.,62.)));
		alpha *= tyre*strip*(1.-smoothstep(.13,1.,t));
		color = vec3(.007,.006,.006);
	}
	ALBEDO = color+heat;
	EMISSION = heat*.43;
	ALPHA = clamp(alpha,0.,1.) * smoothstep(.29,1.45,-VERTEX.z);
}
