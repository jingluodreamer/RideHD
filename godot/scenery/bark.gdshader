shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying vec3 pigment;
varying vec3 local;

// Stretch the grain vertically in model space. This keeps the bark aligned
// over successive trunk segments and avoids sliding as the road scrolls.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.0933, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float field(vec2 p) {
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 cell = floor(p);
	return mix(mix(hash(cell), hash(cell+vec2(1,0)), f.x),
		mix(hash(cell+vec2(0,1)), hash(cell+vec2(1,1)), f.x), f.y);
}

void vertex() {
	local = VERTEX;
	pigment = pow((COLOR.rgb+0.055)/1.055,vec3(2.4));
}

void fragment() {
	vec2 uv = vec2(dot(local.xz,vec2(0.73,0.81)), local.y);
	uv.x += 0.11 * field(uv * 3.8);
	float veins = field(uv * vec2(38.0,4.7));
	float speckle = field(uv * vec2(108.0,59.0));
	float cracks = smoothstep(0.19,0.51,veins * 0.67 + speckle * 0.33);
	float patina = field(local.zy * vec2(8.0,4.1)) * 0.38;
	ALBEDO = pigment * (0.18 + 0.37 * cracks + 0.31 * speckle + patina) * smoothstep(-1.1,1.6,local.y);
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
}
