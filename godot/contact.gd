extends RefCounted
## Contacts use local lane and centreline distances in metres. Wheel centres
## are 1.43 m apart. The bars are wider than the tyres at the ends.
const REACH := 1.03
const HALF_BAR := .36
const END_RADIUS := .49
const BIKE_RADIUS := .67
const BODY_REACH := .67
const SHOULDER := .78
const SHOULDER_RADIUS := .42
const FULL_WIDTH := HALF_BAR+SHOULDER

static func bike_width(bank: float, side: float) -> float:
	# Project the bent knee and shoulder separately from the tyres.
	# The outside of a leaning bike still has a wheel on the ground.
	var lean := bank*side
	return HALF_BAR+SHOULDER*lean if lean>=0. else maxf(.15,HALF_BAR+.55*lean)

# At the end of a barrier only the portion of the bike beyond the
# end plane can touch it. A tyre reaches farther than the rider's body.
static func end_width(distance: float, reach: float) -> float:
	if distance>=REACH:
		return 0.
	var wheel := minf(reach,HALF_BAR)
	var clearance := span(distance,Vector2(wheel,REACH),wheel-.05)
	if reach>HALF_BAR and distance<BODY_REACH:
		clearance = maxf(clearance,span(distance,Vector2(reach,BODY_REACH),minf(SHOULDER_RADIUS,reach)))
	return clearance

static func pair_span(dz: float, relative_lean: float) -> float:
	# Two bikes banking together keep the same space between their bars.
	# Opposite leans can touch at the shoulders but not at the axles.
	var bars := maxf(.44,2.*HALF_BAR+SHOULDER*relative_lean)
	var wheels := minf(2.*HALF_BAR,bars)
	var width := span(dz,Vector2(wheels,2.*REACH),minf(BIKE_RADIUS,wheels-.05))
	if bars>wheels and absf(dz)<2.*BODY_REACH:
		width = maxf(width,span(dz,Vector2(bars,2.*BODY_REACH),SHOULDER_RADIUS))
	return width

static func car_span(dz: float, car: Vector2, reach: float) -> float:
	var size := car+Vector2(minf(reach,HALF_BAR),REACH)
	var width := span(dz,size,END_RADIUS)
	if reach>HALF_BAR and absf(dz)<car.y+BODY_REACH:
		width = maxf(width,span(dz,car+Vector2(reach,BODY_REACH),SHOULDER_RADIUS))
	return width

static func _inside(p: Vector2, core: Vector2, r2: float) -> bool:
	var delta := (p.abs()-core).max(Vector2.ZERO)
	return delta.length_squared() < r2

# Sweep the relative motion of both vehicles against the rounded envelope.
# Check end points, the two straight spans and the four corner arcs. A tangent
# with no overlap is a clean pass, even across a frame with several ticks.
static func sweep(start: Vector2, end: Vector2, size: Vector2, radius: float) -> bool:
	if minf(start.x,end.x)>=size.x or maxf(start.x,end.x)<=-size.x or minf(start.y,end.y)>=size.y or maxf(start.y,end.y)<=-size.y:
		return false
	var core := size-Vector2.ONE*radius
	var r2 := radius*radius
	if _inside(end,core,r2) or _inside(start,core,r2):
		return true
	var motion := end-start
	var length2 := motion.length_squared()
	if length2<1.e-10:
		return false
	for s: float in [-1.,1.]:
		if motion.x!=0.:
			var t := (s*size.x-start.x)/motion.x
			if t>=0. and t<=1. and absf(start.y+t*motion.y)<=core.y:
				return true
		if motion.y!=0.:
			var t := (s*size.y-start.y)/motion.y
			if t>=0. and t<=1. and absf(start.x+t*motion.x)<=core.x:
				return true
		for side: float in [-1.,1.]:
			var corner := Vector2(core.x*side,core.y*s)
			var k := clampf((corner-start).dot(motion)/length2,0.,1.)
			if (start+motion*k).distance_squared_to(corner)<r2:
				return true
	return false

static func span(dz: float, size: Vector2, radius: float) -> float:
	var tip := clampf(absf(dz)-size.y+radius,0.,radius)
	return size.x-radius+sqrt(maxf(0.,radius*radius-tip*tip))
