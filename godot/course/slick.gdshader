shader_type spatial;
render_mode depth_prepass_alpha, cull_disabled, diffuse_burley;
uniform sampler2D abrasion : repeat_enable, filter_linear_mipmap;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float substance = 0.;
instance uniform float variant = 0.;

void fragment() {
	vec2 p = UV - .5;
	vec2 uv = UV*.53 + variant*vec2(.131,.039);
	float noise = texture(abrasion,uv).r;
	float clump = texture(abrasion,uv*.178).r;
	float dist = length(p*vec2(1.04,.96));
	float mask = smoothstep(.02,.075, .345-dist + (noise-.69)*.32 + (clump-.68)*.69 + .034*sin(p.x*24.2+variant));
	float angle = dot(NORMAL,VIEW);
	float oil = step(substance,.5);
	float clear = smoothstep(.5,1.,substance)*(1.-step(1.5,substance));
	vec3 aggregate = texture(gravel,uv*1.35).rgb;
	vec3 film = vec3(.011,.015,.019)+(.5+.5*cos(vec3(1.,3.,5.)+(clump+angle)*11.))*.019;
	ALBEDO = mix(mix(aggregate*vec3(.78,.69,.52),vec3(.055,.075,.096),clear),film,oil);
	ROUGHNESS = mix(mix(.87,.14,clear),.19,oil);
	SPECULAR = .38+.33*max(oil,clear);
	ALPHA = mask * mix(.86,.80,oil);
}
