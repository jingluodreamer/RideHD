#include "res://racing_numbers.gdshaderinc"

float paint_aa(float sd) {
	float w = max(.00024, fwidth(sd)*.61);
	return 1.-smoothstep(-w,w,sd);
}

vec3 race_stencil(vec3 base, vec2 p, int entry, vec3 paper, vec3 ink, vec3 flare) {
	float aa = max(.004,length(fwidth(p))*.41);
	if (max(abs(p.x),abs(p.y))>.97 || aa>.19) return base;
	int id = racing_number(entry);
	float d = min(plate_digit(p+vec2(.325,.0),id/10),plate_digit(p-vec2(.325,.0),id%10));
	float rule = max(abs(p.y+.564)-.019,abs(p.x+.113)-.604);
	vec3 stamp = mix(base,ink,1.-smoothstep(.052-aa,.052+aa,d));
	stamp = mix(stamp,flare,1.-smoothstep(-aa,aa,rule));
	stamp = mix(stamp,paper,1.-smoothstep(-aa,aa,d));
	return mix(base,stamp,1.-smoothstep(.07,.19,aa));
}

uniform sampler2D makes : filter_linear_mipmap_anisotropic, repeat_disable;

// Match the lettering to the native showroom. The frame number refers
// to a row in makers.svg, indexed by simulator model, not menu order.
vec3 maker_mark(vec3 p, vec3 base, int variant, bool small, vec3 ink, vec3 pearl) {
	vec2 q;
	if (small) {
		q = vec2(-(p.z+.241)*sign(p.x),.928-p.y);
		q /= vec2(.251,.050);
	} else {
		float z = p.z+.441;
		q = vec2(-z*sign(p.x),.787-p.y-.345*z);
		q /= vec2(.311,.06);
	}
	float footprint = length(fwidth(q));
	if (max(abs(q.x),abs(q.y))>.5 || footprint>.46) return base;
	int row = int[](0,1,2,3,4,0,1,5,2,6,5,7,2,4,6)[clamp(variant,0,14)];
	vec2 uv = (q+vec2(.5,.5+float(row)))*vec2(1.,.125);
	float label = texture(makes,uv).a;
	float field = max(abs(q.x-.043*q.y)-.469,abs(q.y)-.457);
	float visibility = 1.-smoothstep(.19,.46,footprint);
	vec3 card = mix(base,ink,paint_aa(field)*.8);
	card = mix(card,pearl,label);
	return mix(base,card,visibility);
}

// A tapered pinstripe runs around the intake onto the brows.
vec3 nose_paint(vec3 p, vec3 base, vec3 pearl, vec3 black) {
	float x = abs(p.x);
	float v = p.y-.901+.24*(x-.059)-.23*(p.z+.945);
	float fade = 1.-smoothstep(-.836,-.702,p.z);
	float gate = smoothstep(.016,.076,x);
	vec3 line = dot(base,vec3(.23,.66,.11))>.53 ? black : pearl;
	base = mix(base,black,paint_aa(v+.017)*fade);
	base = mix(base,line,paint_aa(abs(v)-.006)*gate*fade);
	return base;
}

// Project the stencil in metres on both cheeks. Mirror the decal space
// on the opposite side, keeping the order of the digits unchanged.
vec3 number_panel(vec3 p, vec3 base, int part, int entry, vec2 tail, bool small, vec3 paper, vec3 ink) {
	vec3 flare = vec3(.965,.126,.011);
	if (part==13 && abs(p.x)>.095) {
		float z = p.z-.596-.34*tail.x;
		float y = p.y-.91-.89*tail.y-(.18+tail.y)*z;
		return race_stencil(base,vec2(-z*sign(p.x),y)/.075,entry,paper,ink,flare);
	}
	if (part==2 && abs(p.x)>.118) {
		vec2 label = small ? vec2(-.451,.708) : vec2(-.405,.651);
		vec2 uv = vec2((label.x-p.z)*sign(p.x),p.y-label.y);
		return race_stencil(base,uv/(small ? .097 : .121),entry,paper,ink,flare);
	}
	return base;
}

// Continuous painted stripes span the cheek, tank and undertray.
vec3 works_paint(vec3 p, vec3 red, vec3 pearl, vec3 black, int part) {
	vec3 flare = vec3(.965,.126,.011);
	vec3 graphite = vec3(.019,.024,.034);
	vec3 pigment = red;
	float flank = abs(p.x);
	float z = p.z;
	float y = p.y;
	vec3 contrast = dot(red, vec3(.23,.66,.11))>.53 ? black : pearl;
	if (part==13) {
		float line = y-.886-.255*(z-.561);
		pigment = mix(pigment,graphite,paint_aa(line+.043));
		pigment = mix(pigment,contrast,paint_aa(abs(line+.022)-.011));
		pigment = mix(pigment,flare,paint_aa(abs(line+.042)-.003));
		float flash = flank-.054+.109*(z-.74);
		float crown = smoothstep(.903,.974,y);
		pigment = mix(pigment,black,crown*paint_aa(flash));
		pigment = mix(pigment,pearl,crown*paint_aa(abs(flash)-.004));
	} else if (part==18) {
		float tank = y-.777+.092*cos(6.3*z-.66);
		float line = flank-.06-.09*(z+.25);
		pigment = mix(pigment,graphite,paint_aa(tank));
		pigment = mix(pigment,contrast,paint_aa(abs(tank-.021)-.012));
		pigment = mix(pigment,flare,paint_aa(abs(tank+.001)-.003));
		pigment = mix(pigment,black,paint_aa(line));
		pigment = mix(pigment,contrast,paint_aa(abs(line-.009)-.004));
	} else {
		float arc = y-.495+.421*(z+.42)-.445*(z+.44)*(z+.44);
		float sweep = y-.701+.42*(z+.43);
		float opening = smoothstep(-.76,-.351,z);
		pigment = mix(pigment,black,paint_aa(arc+.093));
		pigment = mix(pigment,contrast,paint_aa(abs(arc+.019)-.061*opening));
		pigment = mix(pigment,flare,paint_aa(abs(arc+.089)-.005));
		pigment = mix(pigment,graphite,paint_aa(-sweep-.032)*.92);
		pigment = mix(pigment,contrast,paint_aa(abs(sweep-.014)-.009));
		pigment = mix(pigment,flare,paint_aa(abs(sweep-.035)-.004));
	}
	return pigment;
}
