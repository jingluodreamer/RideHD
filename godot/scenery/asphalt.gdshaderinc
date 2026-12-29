// The asphalt scan includes two full-length fissures. Keep stretches of each
// and blend the other stretches into intact aggregate from the same scan.
// Return identical coordinates and coverage for colour, normals and wear.
float asphalt_patch(vec2 cell) {
	vec3 h = fract(cell.xyx*vec3(0.1031,0.0933,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void asphalt_uv(vec2 metres, out vec2 source, out vec2 fill, out float coverage) {
	source = metres*0.245;
	vec2 wave = vec2(0.618,1.62)*source.y + vec2(1.7,-0.9)*source.x;
	source.x += dot(sin(wave),vec2(0.059,0.014));
	fill = source+vec2(0.266,0.419);
	vec2 block = vec2(floor(source.x),source.y*0.48);
	float mark = mix(asphalt_patch(floor(block)),asphalt_patch(floor(block)+vec2(0,1)),
		smoothstep(0.0,1.0,fract(block.y)));
	vec2 distance_to_line = abs(fract(source.x)-vec2(0.124,0.758));
	vec2 seam = 1.0-smoothstep(vec2(0.039,0.047),vec2(0.074,0.101),distance_to_line);
	coverage = seam.x*(1.0-smoothstep(0.62,0.88,mark))+seam.y*smoothstep(0.27,0.63,mark);
	coverage *= 1.0-smoothstep(0.016,0.117,fwidth(source.x));
}
