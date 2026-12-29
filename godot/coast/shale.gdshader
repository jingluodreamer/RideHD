shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D cliff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float level;

varying vec3 point;

void vertex() {
	// Outcrops rise out of the sea. Dry shoulder stones keep their road height.
	if (INSTANCE_CUSTOM.x>.5) {
		VERTEX.y += min(0.,level-MODEL_MATRIX[3].y)/length(MODEL_MATRIX[1].xyz);
	}
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// Weathered faces keep the same bedding direction through adjacent rocks.
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	face *= sign(dot(face,VIEW));
	vec3 n = mat3(INV_VIEW_MATRIX)*face;
	vec3 weight = pow(abs(n),vec3(3.));
	weight /= max(.001,weight.x+weight.y+weight.z);
	vec2 uv = point.xz*.069;
	vec2 slope = point.y*vec2(.13,.16)+point.xz*.015;
	float mottle = texture(weather,uv*.64).r;
	float grain = texture(cliff,uv*2.24).g;
	float flecks = texture(cliff,uv*7.73+slope*.42).r;
	float storm = texture(weather,point.xz*.34+point.y*.22).r;
	float gravel = texture(detail,point.xy*.127).r * weight.z;
	gravel += texture(detail,point.zy*.138).g * weight.x;
	gravel += texture(detail,point.xz*.162).r * weight.y;
	float strata = texture(weather,slope+point.y*.19+uv*.14+mottle*.13).r;
	float seams = smoothstep(.45,.53,strata)-smoothstep(.53,.56,strata);
	float wet = 1.-smoothstep(-.24,.83,point.y-level-.37*grain);
	vec3 stone = mix(vec3(.025,.023,.024),vec3(.129,.113,.097),smoothstep(.19,.74,mottle));
	stone *= .21+gravel*1.31+grain*.73+.43*strata-.23*seams+flecks*.79+.40*storm;
	float lichens = smoothstep(.53,.82,mottle*.56+grain*.74)*smoothstep(.4,.92,n.y);
	stone = mix(stone,vec3(.137,.143,.046),lichens*.69);
	vec3 scrub = texture(grass,point.xz*.109).rgb*vec3(.76,.48,.25);
	vec3 meadow = mix(scrub,texture(cliff,point.xz*.147).rgb*.57,smoothstep(.39,.87,mottle));
	stone = mix(stone,meadow*(.58+.43*storm+.41*flecks),UV.x);
	NORMAL = normalize(face+mat3(VIEW_MATRIX)*vec3(gravel-.2,.0,storm-.48)*.63);
	ALBEDO = mix(stone,stone*vec3(.36,.44,.53),wet);
	ROUGHNESS = mix(.88,.41,wet);
	SPECULAR = .23;
}
