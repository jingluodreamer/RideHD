extends RefCounted

const Geometry = preload("geometry.gd")
const UP := Vector3.UP
const GOLDEN_ANGLE := 2.39996323
var wood: Geometry
var canopy := Geometry.new()
var silhouette := Geometry.new()
var random := RandomNumberGenerator.new()


func build(kind: String, variant: int, solid: Geometry) -> Geometry:
	wood = solid
	random.seed = 7163 * (variant+1) + kind.hash()
	match kind:
		"oak": oak(variant)
		"pine": pine(variant)
		"palm": palm(variant)
		"bush": bush(variant)
	# The leaf shader fades supplementary sprays by 54 m. Beyond
	# that, select only the surviving quads before the vertex stage.
	if not silhouette.indices.is_empty():
		canopy.lods[.09] = silhouette.indices
	return canopy


func r(low: float, high: float) -> float:
	return random.randf_range(low,high)


func radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))


func stem(a: Vector3, b: Vector3, r0: float, r1: float, c: Color, n := 7) -> void:
	var delta := (b-a).normalized()
	wood.tube(a-delta*r0*0.35,b+delta*r1*0.31,r0,r1,c,n,Geometry.MATTE,false,0.21)


# Every texture starts at a woody junction. Bend the width axis toward the
# viewer's normal at both edges for a round clump, even in profile.
func spray(tile: int, base: Vector3, tip: Vector3, half: Vector3, tint: Color,
	normal: Vector3, shadow := 0.62, detail := false) -> void:
	var uv := 0.5*Vector2(tile%2,tile/2)
	var across := half.normalized()*0.59
	var n := normal.normalized()+UP*0.18
	var high := tip-base
	n += 0.17 * high.normalized()
	var lower := n-UP*0.32
	# The extra sprays share a twig's footprint. Mark them in vertex alpha
	# so the shadow pass needs only one silhouette per woody branch.
	# Geometry.point stores a quarter of this value in the alpha channel.
	var mask := 1.+float(canopy.positions.size()/4%17)*.125 if detail else 0.
	# Crop transparent outer wedges of the needle atlas without changing
	# the texture scale. The dense lower spray still spans its full width.
	var low := .948 if tile==1 else 1.
	var high_width := .66 if tile==1 else 1.
	var upper := half*(.84+.14*absf(n.y))*high_width
	var l := .25*(1.-low)
	var h := .25*(1.-high_width)
	var start := canopy.point(base-half*low,(lower-across*low).normalized(),tint*shadow,uv+Vector2(l,.5),mask)
	canopy.point(base+half*low,(lower+across*low).normalized(),tint*shadow,uv+Vector2(.5-l,.5),mask)
	canopy.point(tip+upper,(n+across*high_width).normalized(),tint,uv+Vector2(.5-h,0.),mask)
	canopy.point(tip-upper,(n-across*high_width).normalized(),tint,uv+Vector2(h,0.),mask)
	canopy.join(start,start+1,start+2,start+3)
	if not detail:
		silhouette.join(start,start+1,start+2,start+3)


func oak(v: int) -> void:
	var bark := Color("675346")
	var leaf: Color = [Color("91a156"),Color("899848"),Color("afac55"),Color("748c4c")][v%4]
	var a := radial(r(0,TAU))
	var size := r(0.83,1.15)
	var hip := a*r(0.13,0.61)+UP*1.24
	var fork := hip + UP*r(0.93,1.68) + radial(r(0,TAU))*0.46
	var top := fork + UP*size*2.71 + radial(r(0,TAU))*0.64
	stem(Vector3.DOWN*0.53,hip,0.59,0.37,bark,17)
	stem(hip,fork,0.395,0.31,bark,15)
	stem(fork,top,0.32,0.122,bark,11)
	for i in 9:
		stem(hip*0.74,radial(i*GOLDEN_ANGLE)*r(0.75,1.51)-UP*0.24,0.18,0.13,bark,6)
	for j in 12:
		var t := j/11.0
		var origin := fork.lerp(top,t*t)
		var angle := GOLDEN_ANGLE*j + r(-0.27,0.27)
		var outward := radial(angle)
		var spread := size*(1.0-pow(t,2.5)*0.91)
		var elbow := origin+outward*spread*r(1.0,1.93)+UP*r(0.31,1.25)
		var arm := elbow+radial(angle+r(-0.47,0.47))*spread*r(0.71,1.8)+UP*r(0.13,1.32)
		stem(origin,elbow,0.19-t*0.06,0.14-t*0.047,bark)
		stem(elbow,arm,0.139-t*0.047,0.068,bark)
		for k in 4:
			var dir := radial(angle-1.78+k*1.20+r(-0.25,0.25))
			var foot := elbow.lerp(arm,0.53) if k==0 else arm
			var end := foot+dir*r(0.46,1.23)+UP*r(0.24,1.18)
			stem(foot,end,0.078,0.027,bark,5)
			var shade := leaf*r(0.85,1.15)*(0.88+0.12*t)
			for i in 8:
				var facing := radial(i*GOLDEN_ANGLE+angle)
				var vec := facing*r(0.39,1.46)+UP*r(0.16,1.42)
				var width := facing.cross(UP).rotated(vec.normalized(),r(-1.2,1.2))
				var base := end-dir*r(0.0,0.45)-UP*0.42
				spray(0,base,base+vec.normalized()*r(1.62,2.34),width*r(0.69,1.16),
					shade*r(0.87,1.18),facing*0.65+outward*0.33+UP*r(0.16,1.0),0.62,(i+j)%3!=0)


func pine(v: int) -> void:
	var height := r(12.4,18.3)
	var bark := Color("745846")
	var leaf: Color = [Color("5d8157"),Color("688849"),Color("658068"),Color("7e9151")][v%4]
	var top := UP*height+radial(r(0,TAU))*r(0.18,0.88)
	var low := r(5.9,6.7)/height if v>=4 else r(0.145,0.33)
	# Broader roots stay on the outer stands. Pines on narrow shoulders
	# keep the same trunk footprint as the collision-aligned tree.
	var foot := Vector3.DOWN*0.7
	var heel := foot.lerp(top,1.63/(height+0.7))
	stem(foot,heel,0.52 if v<4 else 0.37,0.311,bark,15)
	stem(heel,top,0.311,0.027,bark,15)
	for i in 21:
		var f := i/20.0
		var b := lerpf(low,0.994,f)
		var span := height*r(0.126,0.193)*(1.13-pow(f,1.14))
		var level := r(0,TAU)
		var count := 5 if i>14 else 8
		for j in count:
			var angle := level + TAU*j/count + r(-0.26,0.26)
			var d := radial(angle)
			var reach := span*r(0.75,1.21)
			var base := top*b + UP*r(-0.37,0.25)
			var end := base + d*reach + UP*r(-0.29,0.84)
			var mid := base.lerp(end,0.47) - UP*reach*0.14
			var shade := leaf*r(0.81,1.15)
			if i<7 or (i<12 and j%2==0):
				stem(base,mid,0.066,0.027,bark,4)
			var w := clampf(reach*0.48,0.34,1.11)
			var center := base.lerp(mid,0.26)
			for k: float in [-1.0,1.0]:
				var across := (d.cross(UP)*k+UP*r(0.31,1.2)).normalized()
				var tip := end+UP*(0.25*k+0.25*f)
				spray(1,center,tip,across*w,shade,d+UP*0.68+across*0.42,0.57,(k>0.)==bool((i+j)%2))
			if i<16:
				var dir := radial(angle+r(-1.47,1.47))
				var tip := mid+dir*w+UP*r(0.2,0.89)
				spray(1,mid,tip,dir.cross(UP)*w*0.77,shade,dir+UP*0.84,0.62,true)
	for j in 6:
		spray(1,top-UP*0.75,top+UP*r(0.36,0.92)+radial(j)*r(0.18,0.56),radial(j).cross(UP)*0.305,leaf,radial(j)+UP*0.78)


func palm(v: int) -> void:
	var height := r(8.3,13.2)
	var bend := radial(r(0,TAU))*r(0.4,1.91)
	var crown := UP*height+bend
	var prev := Vector3.DOWN*0.62
	var base := 0.44
	var colors := [Color("917455"),Color("977956"),Color("856d52")]
	for j in 37:
		var t := (j+1)/37.0
		var next := UP*height*t+bend*(1.0-pow(1.0-t,1.65))
		var radius := 0.219+0.14*exp(-t*10.0)+pow(t,8.0)*0.087
		stem(prev,next,base,radius+0.008,colors[(v+j)%3],12)
		prev = next
		base = radius
	for i in 44:
		var t := i/43.0
		var dir := radial(i*GOLDEN_ANGLE)
		var width := dir.cross(UP)
		var dry := i<13
		var elevation := lerpf(-1.1,1.29,t)+r(-0.17,0.18)
		var length := r(1.52,2.43) if dry else r(2.75,3.98)
		var tint := Color("bb8657")*r(0.59,1.08) if dry else Color("87a04e")*r(0.80,1.24)
		var start := crown+UP*(t-0.42)
		var first := canopy.positions.size()
		var w := length*r(0.152,0.25)
		for n in 7:
			var f := n/6.0
			var phi := elevation + 0.43 - 0.89*f
			var center := start + length*f*(dir*cos(phi)+UP*sin(phi))
			var normal := UP*cos(phi)-dir*sin(phi)
			for side in [-1.0,1.0]:
				var across: Vector3 = width * side
				var uv := Vector2(0.25+side*0.25,1.0-f*0.5)
				canopy.point(center+across*w,(normal+across*0.41).normalized(),tint*(0.71+f*0.29),uv)
			if n>0:
				var q := first+(n-1)*2
				canopy.join(q,q+1,q+3,q+2)


func bush(v: int) -> void:
	var leaf: Color = [Color("a6ac75"),Color("abb464"),Color("b5a763"),Color("8f9b62")][v%4]
	var size := r(0.56,1.44)
	for i in 34:
		var angle := i*GOLDEN_ANGLE
		var d := radial(angle)
		var origin := d*r(0.0,0.41)*size - UP*0.14
		var top := origin+d*r(0.09,0.82)*size+UP*r(0.47,1.19)*size
		var half := d.cross(UP).rotated(UP,r(-1.0,1.0))*r(0.41,0.84)*size
		spray(3,origin,top,half,leaf*r(0.78,1.18),d+UP*r(0.2,0.76),0.52,i%2==0)
