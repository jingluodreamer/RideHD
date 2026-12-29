extends RefCounted

const Geometry = preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const MATTE := Geometry.MATTE
const STEEL := Geometry.STEEL
const SILVER := Color("acaaa0")
const DARK := Color("3e4241")
const WOOD := Color("624735")
const YELLOW := Color("f9b712")
const INK := Color("101112")
const WHITE := Color("ebebd8")

var g: Geometry


func build(kind: String, variant: int, solid: Geometry) -> void:
	g = solid
	var s := 1.0 if variant%2==0 else -1.0
	match kind:
		"pole": pole(variant)
		"lamp": streetlight(-s)
		"barrier": barrier()
		"sign": warning(variant,s)
		"chevron": chevron(s)
		"rock": rocks(variant)


func pole(v: int) -> void:
	# The three top insulators are 1.02 m apart, at a height of 9.66 m.
	var c := Color("73543d") if v%2 else Color("5f4938")
	var insulator := Color("607671")
	g.tube(-Y*0.62,Y*9.65,0.186,0.122,c,13,MATTE,true,0.18)
	for k in 2:
		var y := 9.4-1.38*k
		var z := 0.154 if k==0 else -0.154
		var center := Vector3(0,y,z)
		g.box(center,Vector3(2.54,0.141,0.116),c*1.24)
		for j in range(-1,2):
			var top := center+X*j*1.02+Y*0.071
			g.tube(top,top+Y*0.212,0.033,0.033,DARK,6,STEEL)
			for d in 3:
				var at := top+Y*(0.057+d*0.047)
				g.tube(at,at+Y*0.037,0.082,0.054,insulator,8,Geometry.GLASS,true)
			if j:
				g.tube(center-Y*0.918,center+X*j*0.847,0.021,0.021,DARK,4,STEEL)
	if v%2==0:
		var p := Vector3(0.409,6.38,-0.021)
		g.tube(p-Y*0.516,p+Y*0.492,0.268,0.268,Color("a8aaa3"),14,STEEL,true)
		for y: float in [-0.486,0.451]:
			g.tube(p+Y*y,p+Y*(y+0.063),0.292,0.292,Color("898985"),14,STEEL,true)
			g.box(Vector3(0.19,p.y+y,0),Vector3(0.354,0.08,0.08),DARK,STEEL)
		for i in 2:
			var base := p+X*(i*0.18-0.09)+Y*0.5
			g.tube(base,base+Y*0.202,0.061,0.051,insulator,8,Geometry.GLASS,true)
			g.tube(base+Y*0.202,Vector3(i*1.02,8.21,-0.15),0.013,0.013,DARK,5)
		g.tube(Vector3(0.112,0,0.147),Vector3(0.112,6.47,0.104),0.018,0.018,SILVER,6,STEEL)
	else:
		g.box(Vector3(0,4.5,0.161),Vector3(0.204,0.402,0.143),Color("98968b"),STEEL)
	g.box(Vector3(0,2.06,0.16),Vector3(0.092,0.14,0.026),Color("d2b575"),STEEL)


func streetlight(s: float) -> void:
	var steel := Color("989c9c")
	g.tube(-Y*0.251,Y*0.28,0.301,0.247,Color("8b8680"),8,MATTE,true)
	g.tube(Y*0.26,Y*0.41,0.198,0.192,DARK,8,STEEL,true)
	g.tube(Y*0.41,Y*6.64,0.114,0.069,steel,12,STEEL)
	g.box(Vector3(0,0.934,0.094),Vector3(0.116,0.315,0.036),DARK,STEEL)
	var point := Y*6.61
	for i in 7:
		var angle := PI*0.5*(i+1)/7.0
		var next := Vector3(s*(1.0-cos(angle))*1.61,6.61+sin(angle)*1.59,0.0)
		g.tube(point,next+(next-point).normalized()*0.018,0.069,0.069,steel,9,STEEL)
		point = next
	var lamp := point+X*s*0.973
	g.tube(point-X*s*0.013,lamp,0.069,0.058,steel,9,STEEL)
	var base := lamp-X*s*0.203
	var cap := lamp+X*s*0.446
	g.tube(base,lamp+X*s*0.064,0.098,0.219,steel,10,STEEL,true)
	g.tube(lamp+X*s*0.064,cap,0.219,0.113,steel,10,STEEL,true)
	g.box(lamp+X*s*0.106-Y*0.137,Vector3(0.603,0.091,0.359),DARK,STEEL)
	g.box(lamp+X*s*0.116-Y*0.196,Vector3(0.522,0.074,0.289),Color("e9dfbf"),Geometry.GLASS,0.14)


# Continuous pressed steel W-beam. Adjacent runs meet at ±2 m on Z.
func barrier() -> void:
	for s: float in [-1.0,1.0]:
		var post := Z*s
		g.box(post+Y*0.215,Vector3(0.139,1.046,0.177),Color("68523c"))
		g.box(post+Y*0.61,Vector3(0.244,0.229,0.138),Color("52463d"))
		for x: float in [-1.0,1.0]:
			g.box(post+Y*0.748+X*x*0.164,Vector3(0.043,0.073,0.117),YELLOW,Geometry.GLASS,0.09)
			g.disk(post+Y*0.56+X*x*0.135,X*x,0.027,DARK,8,STEEL)
	var contour := [Vector2(0.11,0.426),Vector2(0.181,0.449),Vector2(0.183,0.493),
		Vector2(0.126,0.55),Vector2(0.126,0.592),Vector2(0.183,0.637),
		Vector2(0.183,0.687),Vector2(0.117,0.729),Vector2(0.064,0.731)]
	for s: float in [-1.0,1.0]:
		for i in contour.size()-1:
			var p: Vector2 = contour[i]
			var q: Vector2 = contour[i+1]
			var n := Vector3(s*(q.y-p.y),p.x-q.x,0).normalized()
			var a := Vector3(s*p.x,p.y,2.006)
			var b := Vector3(s*q.x,q.y,2.006)
			g.face(a,a-Z*4.012,b-Z*4.012,b,SILVER,n,STEEL)


func post(height: float) -> void:
	g.box(Vector3(0,height*0.5-0.26,0),Vector3(0.09,height+0.52,0.089),Color("847562"))
	g.box(Vector3(0,0.44,0.046),Vector3(0.073,0.116,0.009),WHITE,Geometry.GLASS)


func chevron(s: float) -> void:
	post(1.964)
	var center := Vector3(0,1.621,0.059)
	g.box(center,Vector3(0.818,1.021,0.043),DARK,STEEL)
	var ink := center+Z*0.028
	g.face(ink-X*0.401-Y*0.501,ink+X*0.401-Y*0.501,ink+X*0.401+Y*0.501,ink-X*0.401+Y*0.501,
		YELLOW,Z,MATTE,0.087)
	var point := ink+X*s*0.369+Z*0.006
	for y: float in [-1.0,1.0]:
		var edge := point-X*s*0.379+Y*y*0.472
		var span := X*s*0.335
		g.face(point,edge,edge-span,point-span,INK,Z)


func warning(v: int, s: float) -> void:
	post(2.301)
	var center := Vector3(0,2.155,0.068)
	var side := 0.791
	var back := center-Z*0.018
	g.face(back+X*side,back+Y*side,back-X*side,back-Y*side,SILVER,-Z,STEEL)
	for i in 3:
		var p := center+Z*i*0.013
		var r := side-i*0.034
		var c := INK if i==1 else YELLOW
		g.face(p+X*r,p+Y*r,p-X*r,p-Y*r,c,Z,MATTE,0.065)
	var ink := center+Z*0.042
	if v==2:
		g.box(ink,Vector3(0.117,0.86,0.011),INK)
		g.box(ink+Y*0.034,Vector3(0.844,0.105,0.011),INK)
	elif v==3:
		g.box(ink-X*0.095,Vector3(0.117,0.775,0.011),INK)
		var p := ink+X*0.271-Y*0.394
		var q := p+Y*0.235
		var a := ink-X*0.096+Y*0.174
		g.face(p-X*0.051,p+X*0.051,q+X*0.051,q-X*0.051,INK,Z)
		g.face(q-X*0.051,q+X*0.051,a+X*0.056,a-X*0.06,INK,Z)
	else:
		var start := ink-X*s*0.168-Y*0.337
		var bend := start+Y*0.348
		g.face(start-X*0.059,start+X*0.059,bend+X*0.059,bend-X*0.059,INK,Z)
		var left := bend-X*s*0.059
		var right := bend+X*s*0.059
		for i in 8:
			var t := PI*(i+1)/16.0
			var d := X*s*(1.0-cos(t))+Y*sin(t)
			var a := bend-X*s*0.059+d*0.24
			var b := bend+X*s*0.059+d*0.122
			g.face(left,right,b,a,INK,Z)
			left = a
			right = b
		var end := ink+X*s*0.124+Y*0.192
		g.face(left,right,end-Y*0.059,end+Y*0.059,INK,Z)
		var p := g.point(end+Y*0.162,Z,INK)
		g.point(end+X*s*0.227,Z,INK)
		g.point(end-Y*0.162,Z,INK)
		g.join(p,p+1,p+2)
	for h: float in [-0.474,0.464]:
		g.disk(ink+Y*h,Z,0.014,SILVER,6,STEEL)


func rocks(v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4211*v+73
	var extent := [1.0,1.38,0.73,1.1]
	var t := float(extent[v])
	for j: int in [1,3,2,1][v]:
		var size := Vector3(rng.randf_range(0.93,1.68),rng.randf_range(0.68,1.52),rng.randf_range(0.9,1.34))*t
		var center := Vector3.ZERO
		if j:
			var angle := rng.randf_range(-0.6,0.46)+j*2.75
			center = Vector3(cos(angle),0,sin(angle))*t*1.46
			size *= rng.randf_range(0.46,0.77)
		var count := 11
		var rings := [Vector2(0.89,-0.52),Vector2(1.0,0.11),Vector2(0.84,0.62),Vector2(0.48,0.91)]
		var first := g.positions.size()
		var tint := Color("c4b59c").lerp(Color("c1bdb2"),rng.randf())
		for row in rings.size():
			var level: Vector2 = rings[row]
			for k in count:
				var a := TAU*k/count+rng.randf_range(-0.16,0.16)
				var across := Vector3(cos(a),0,sin(a))
				var point := across*level.x*rng.randf_range(0.81,1.11)+Y*(level.y+rng.randf_range(-0.14,0.083))
				point.x += level.y*0.173
				var normal := ((across+Y*(level.y*level.y+level.y*0.37))/size).normalized()
				g.point(center+point*size,normal,tint*(0.55+row*0.147))
				if row>0:
					var m := first+count*row
					var p := m+k
					var q := m+(k+1)%count
					g.join(p,q,q-count,p-count)
		var apex := g.point(center+size*Vector3(0.185,1.036,0.115),Y,tint)
		for k in count:
			g.join(apex,apex-count+k,apex-count+(k+1)%count)
