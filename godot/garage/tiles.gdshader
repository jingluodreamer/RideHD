shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stones : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 metre;
void vertex() {
	metre = VERTEX.xz;
}
void fragment() {
	vec2 p = metre*2.;
	vec2 tile = floor(p);
	vec2 distance_to_joint = .5 - abs(fract(p)-.5);
	float joint = min(distance_to_joint.x,distance_to_joint.y);
	float aa = max(.0001,fwidth(joint)*.6);
	float inside = smoothstep(.005-aa,.009+aa,joint);
	vec2 uv = p*.061;
	vec3 speckle = texture(concrete,uv).rgb;
	float dust = texture(grit,p*.163).r;
	float variance = fract(dot(tile,vec2(.7653,.27891)))*.10;
	float light = mod(tile.x+tile.y,2.);
	vec3 ceramic = mix(vec3(.032,.034,.041),vec3(.41,.38,.32),light);
	ceramic *= .74 + variance + .37 * speckle + .15*dust;
	float edge = 1.-smoothstep(.011,.023,joint);
	ALBEDO = mix(vec3(.043,.041,.034),ceramic*(1.-.14*edge),inside);
	ROUGHNESS = mix(.87,.22 + .29 * dust + .062 * speckle.g,inside);
	SPECULAR = .52;
	vec2 bevel = sign(fract(p)-.5)*(1.-smoothstep(vec2(.005),vec2(.017),distance_to_joint));
	vec3 detail = texture(stones,p*.113).rgb;
	NORMAL_MAP = vec3(.5+bevel*.22+(detail.xy-.5)*.095,1.);
	NORMAL_MAP_DEPTH = .65;
}
