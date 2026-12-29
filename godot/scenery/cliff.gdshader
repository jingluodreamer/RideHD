shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Poly Haven's Cliff Side by Dario Barresi, James Ray Cock and Jenelle van
// Heerden. CC0, https://polyhaven.com/a/cliff_side
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D occlusion : filter_linear_mipmap, repeat_enable;
uniform sampler2D strata : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;
varying vec3 axis;
varying vec3 pigment;

void vertex() {
	local = VERTEX;
	axis = NORMAL;
	pigment = COLOR.rgb;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 geometric = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(geometric,NORMAL)<0.0) geometric = -geometric;
	vec3 p = local*0.117;
	p.y = -p.y + dot(p.xz,vec2(0.131,0.129));
	vec3 w = pow(abs(axis),vec3(4.0));
	w /= max(0.01,w.x+w.y+w.z);
	vec3 raw = texture(rock,p.zy).rgb*w.x + texture(rock,p.xz).rgb*w.y + texture(rock,p.xy).rgb*w.z;
	float shade = texture(occlusion,p.zy).r*w.x + texture(occlusion,p.xz).r*w.y + texture(occlusion,p.xy).r*w.z;
	vec2 sx = texture(strata,p.zy).xy-0.5;
	vec2 sy = texture(strata,p.xz).xy-0.5;
	vec2 sz = texture(strata,p.xy).xy-0.5;
	vec3 detail = vec3(0,sx.y,sx.x)*w.x + vec3(sy.x,0,sy.y)*w.y + vec3(sz.x,sz.y,0)*w.z;
	vec3 cool = vec3(dot(raw,vec3(0.32,0.49,0.19))) * vec3(1.081,1.17,1.29);
	ALBEDO = pigment * mix(cool,raw,0.225) * shade;
	ROUGHNESS = 0.931;
	AO = shade;
	NORMAL = normalize(mix(NORMAL,geometric,0.556) + mat3(VIEW_MATRIX)*detail*1.38);
}
