shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, fog_disabled;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap;
uniform bool snow;
uniform bool mist;
uniform vec3 valley : source_color;
uniform vec3 summit : source_color;
uniform vec3 air : source_color;
varying vec3 ridge;
varying vec3 slope;

void vertex() {
	ridge = VERTEX;
	slope = NORMAL;
}

void fragment() {
	vec3 n = normalize(slope);
	vec2 patch_uv = ridge.xz*.0046;
	float brush = texture(grass,patch_uv).g;
	float fleck = texture(grass,patch_uv*3.63).r;
	vec2 strata = vec2(dot(ridge.xz,vec2(.68,.71)),-ridge.y+dot(ridge.xz,vec2(.14,-.08)));
	vec3 ledge = texture(rock,strata*.017).rgb;
	float fracture = texture(rock,patch_uv*2.87).g;
	float dry = smoothstep(-.38,.42,UV.x+.69*brush-.27*fleck);
	float steep = 1.-smoothstep(.57,.95,n.y+.09*UV.y-.11*fracture);
	float woods = smoothstep(.37,.55,brush*.67+fleck*.5-.13*UV.x-.15*UV.y);
	vec3 grove = valley * mix(vec3(1.),vec3(.13,.32,.19),woods);
	vec3 earth = mix(grove,summit,dry*.19)*(.47+.81*fleck+.82*brush);
	vec3 stone = summit * (.13 + 1.49*ledge + 1.1*fracture);
	vec3 pigment = mix(earth,stone,steep);
	float gully = smoothstep(.08,.45,abs(UV.y));
	pigment *= 1.-gully*.38;
	if (snow) {
		float cover = smoothstep(.35,.7,n.y+.19*fracture+.0007*ridge.y);
		pigment = mix(stone*.63,vec3(.73,.86,1.)*(.78+.28*brush),cover);
	}
	vec3 bump = vec3(ledge.g-.19,0.,fracture-.20)*1.35;
	NORMAL = mat3(VIEW_MATRIX)*normalize(n+bump);
	// The far range is a scaled backdrop. Attenuate at the represented
	// distance, independently of the scene fog on the race geometry.
	float depth = smoothstep(405.,842.,length(ridge.xz));
	float haze = .39+.28*depth+.23*(1.-smoothstep(0.,49.,ridge.y));
	ALBEDO = pigment*(1.-haze);
	EMISSION = air*haze*(.79+.16*depth);
	if (mist) {
		ALBEDO *= .085;
		EMISSION = mix(EMISSION,vec3(.295,.476,.45),.92);
	}
	ROUGHNESS = 1.;
}
