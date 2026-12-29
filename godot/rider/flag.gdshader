shader_type spatial;
// Thin, double-sided cloth. It still casts on the track, but a moving fold
// shouldn't shadow its own reverse face sample by sample.
render_mode cull_disabled, diffuse_burley, shadows_disabled;

uniform float clock_time;
uniform float swing;

void vertex() {
	// The sleeve is stitched to the staff. Momentum travels from the
	// leading edge to the fly while gravity stays vertical during the swing.
	float span = UV.x;
	float edge = UV.y;
	float travel = clock_time * 10.7;
	float fold = span * 13.1 + 1.94 * edge - travel;
	float flutter = 26.2 * span - 4.2 * edge - 1.55 * travel;
	float draft = .041 * sin(fold) + .016 * sin(flutter);
	float lag = .14 * swing + .057 * cos(3.2 * span - .48 * travel);
	float billow = span * (draft + lag);
	float sag = span * span * (.107 + .023 * cos(fold * .77));
	vec3 down = vec3(-MODEL_MATRIX[0].y,-MODEL_MATRIX[1].y,-MODEL_MATRIX[2].y);
	VERTEX += down * sag;
	VERTEX.z += billow;
	VERTEX.x -= span * (.019 + .037 * abs(swing));
	float slope = draft + lag + span * (.537 * cos(fold) + .419 * cos(flutter) - .182 * sin(3.2*span-.48*travel));
	float roll = span * (.08 * cos(fold) - .067 * cos(flutter));
	NORMAL = normalize(vec3(-slope / .73, roll / .49, 1.));
}

void fragment() {
	vec2 grid = UV * vec2(7.,5.);
	vec2 wave = sin(PI * grid);
	vec2 edge = smoothstep(-max(fwidth(grid)*1.45,vec2(.001)), max(fwidth(grid)*1.45,vec2(.001)), wave);
	float light = abs(edge.x - edge.y);
	vec3 fabric = mix(vec3(.01,.013,.019),vec3(.81,.80,.736),light);
	float rim = min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float aa = max(.0005, fwidth(rim));
	float stitch = 1.-smoothstep(.001,.001+aa,abs(rim-.014));
	fabric *= 1. - .22 * stitch;
	float weave = sin(UV.x * 1750. + 360. * UV.y) * cos(UV.y * 1420.);
	fabric *= .96 + .064 * weave * (1. - smoothstep(.001,.004,fwidth(UV.x)));
	if (UV.x < .032) fabric = vec3(.43,.42,.38);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = fabric;
	EMISSION = fabric * .14;
	ROUGHNESS = .83;
}
