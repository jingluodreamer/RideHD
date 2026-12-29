shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

uniform float seconds;
uniform vec3 velocity;
uniform vec4 portal;
uniform bool snow;
varying float brightness;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 cell = vec3(32.,16.,32.);
	vec3 drift = snow ? vec3(.72,-1.37-seed.w,.49) : vec3(1.78,-13.4-4.6*seed.w,.38);
	vec3 center = seed.xyz*cell + drift*seconds;
	if (snow) {
		center.xz += .49*vec2(sin(seconds*1.47+seed.y*76.),cos(seconds*.94+seed.z*71.));
	}
	vec3 offset = mod(center-CAMERA_POSITION_WORLD+cell*.5,cell)-cell*.5;
	float radius = length(offset);
	float fade = smoothstep(2.2,4.7,radius)*(1.-smoothstep(11.,15.9,radius));
	fade *= 1.-smoothstep(5.5,7.96,abs(offset.y));
	fade *= smoothstep(.0,.86,dot(vec4(offset+CAMERA_POSITION_WORLD,1.),portal));
	vec3 eye = mat3(VIEW_MATRIX)*offset;
	// Project the movement during a short exposure. Close rain rushes
	// out toward the edges without being painted over nearer objects.
	vec3 motion = mat3(VIEW_MATRIX)*(drift-velocity);
	vec2 travel = motion.xy-motion.z*eye.xy/min(-.5,eye.z);
	float speed = length(travel);
	vec2 axis = speed>.01 ? travel/speed : vec2(0.,1.);
	float width = (snow ? .043 : .014)*(.65+.58*seed.w);
	float streak = width+min(.023*max(-eye.z,0.),speed*(snow ? .0028 : .0062));
	eye.xy += vec2(-axis.y,axis.x)*width*VERTEX.x+axis*streak*VERTEX.y;
	POSITION = PROJECTION_MATRIX*vec4(eye,1.);
	brightness = fade*(.53+.47*seed.w)*(snow ? .77 : .35);
}

void fragment() {
	vec2 p = UV*2.-1.;
	ALBEDO = snow ? vec3(1.42,1.61,1.83) : vec3(.42,.68,.98);
	ALPHA = brightness*(1.-smoothstep(.16,1.,dot(p,p)));
}
