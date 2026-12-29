// Arcade rider first, followed by the eight career riders in menu order.
int racing_number(int rider) {
	return int[](47, 17, 71, 27, 72, 74, 41, 12, 21)[clamp(rider, 0, 8)];
}

// Stencil coordinates use one digit height as their unit. The number is
// projected onto each side of the shell, including its tapered return.
float cut_stroke(vec2 p, vec2 a, vec2 b, float half_width) {
	vec2 dir = normalize(b-a);
	vec2 v = p-a;
	float along = dot(v,dir);
	return max(abs(dot(v,vec2(dir.y,-dir.x)))-half_width, max(-along,along-length(b-a)));
}

float plate_digit(vec2 p, int d) {
	p.x -= .18*p.y;
	float y_clip = abs(p.y)-.47;
	if (d==4) {
		float crossbar = max(abs(p.y+.129)-.087,abs(p.x)-.306);
		float stem = max(abs(p.x-.132)-.086,p.y-.213);
		float slope = max(.46*p.y-.282-p.x,p.x+.11-.46*p.y);
		return max(y_clip,min(min(crossbar,stem),max(slope,-p.y-.128)));
	}
	if (d==7) {
		float cap = max(.298-p.y,abs(p.x)-.284);
		float slash = abs(p.x-.445*p.y-.011)-.106;
		float tab = max(abs(p.x+.201)-.083,.15-p.y);
		return max(y_clip,min(cap,min(slash,tab)));
	}
	if (d==1) {
		float spine = abs(p.x-.035)-.104;
		float angle = cut_stroke(p,vec2(-.205,.246),vec2(.105,.441),.098);
		return max(y_clip,min(spine,angle));
	}
	float top = max(abs(p.y-.382)-.087,abs(p.x)-.27);
	float end = max(abs(p.y+.377)-.093,abs(p.x)-.273);
	float hook = max(abs(p.x-.175)-.094,abs(p.y-.264)-.134);
	float mid = cut_stroke(p,vec2(.213,.197),vec2(-.234,-.322),.113);
	return max(y_clip,min(min(top,end),min(hook,mid)));
}
