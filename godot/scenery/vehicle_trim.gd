extends RefCounted
const Geometry = preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BLACK := Color("191b1d")
const STEEL := Color("9e9f9c")
const SEALED := Vector2(0.142,-2.0)


# Convex bezels, lamp lenses and rounded mirror backs. The edge and
# centre normals differ so highlights follow the view as traffic passes.
static func lens(g: Geometry, p: Vector3, n: Vector3, rx: float, ry: float,
	color: Color, finish: Vector2, emission := 0.0, roundness := 1.0) -> void:
	var axis := n.cross(Y).normalized()
	var up := axis.cross(n).normalized()
	var count := 16
	var center := g.point(p+n*0.014,n,color,finish,emission)
	for i in count:
		var t := TAU*i/count
		var x := cos(t)
		var y := sin(t)
		var edge := axis*rx*signf(x)*pow(absf(x),roundness)+up*ry*signf(y)*pow(absf(y),roundness)
		var normal := (n+(axis*x+up*y)*0.369).normalized()
		g.point(p+edge,normal,color*0.724,finish,emission*0.78)
		g.join(center,center+1+i,center+1+(i+1)%count)


static func mirror(g: Geometry, p: Vector3, tint: Color, wide: bool) -> void:
	var w := 0.112 if wide else 0.094
	var h := 0.109 if wide else 0.057
	var first := g.positions.size()
	for i in 12:
		var a := i*TAU/12.0
		var n := X*cos(a)+Y*sin(a)
		var x := w*signf(n.x)*pow(absf(n.x),0.69)
		var y := h*signf(n.y)*pow(absf(n.y),0.69)
		var edge := X*x+Y*y
		g.point(p+edge*0.64-Z*0.051,(n-Z).normalized(),tint,Geometry.PAINT)
		g.point(p+edge,n,tint,Geometry.PAINT)
		g.point(p+edge+Z*0.044,(n+Z*0.271).normalized(),BLACK)
		var j := first+3*i
		var k := first+3*((i+1)%12)
		g.join(j,j+1,k+1,k)
		g.join(j+1,j+2,k+2,k+1)
	lens(g,p-Z*0.051,-Z,w*0.708,h*0.708,tint,Geometry.PAINT,0,0.65)
	lens(g,p+Z*0.045,Z,w,h,BLACK,Geometry.RUBBER,0,0.62)
	lens(g,p+Z*0.051,Z,w*0.862,h*0.862,Color("85949a"),Geometry.GLASS,0,0.62)


# Follow the same shallow bow as the bottom of the windscreen.
static func wipers(g: Geometry, hb: float, ht: float, low: float, high: float, z: float, top: float) -> void:
	for shift: float in [-.43,.45]:
		var center := Vector3(0.,lerpf(low,high,.093),lerpf(z,top,.093)-.019)
		var w := lerpf(hb,ht,.093)
		var start := center+X*((shift-.37)*w)-Z*(.086*(1.-pow(shift-.37,2.)))
		var end := center+X*((shift+.36)*w)-Z*(.086*(1.-pow(shift+.36,2.)))
		g.tube(start,end,.011,.013,BLACK,5,Geometry.RUBBER)
		g.tube(Vector3((shift+.21)*hb,low,z-.083),start.lerp(end,.54)-Z*.012,
			.013,.009,BLACK,5,Geometry.RUBBER)


static func cab_sign(g: Geometry, width: float, waist: float, roof: float, length: float) -> void:
	var sign := Vector3(0,roof+0.039,0.243)
	g.box(sign,Vector3(0.824,0.065,0.288),BLACK)
	var front := sign-Z*0.143
	var h := Y*0.197
	var side := X*0.379
	var cap := X*0.305
	var lens_color := Color("ffe4a3")
	for s: float in [-1.0,1.0]:
		var a := sign+Z*0.139*s
		var b := sign+Z*0.069*s+h
		g.face(a-side,a+side,b+cap,b-cap,lens_color,(Z*s+Y*0.271).normalized(),Geometry.GLASS,0.28)
		g.face(front+side*s,front+side*s+Z*0.278,b+cap*s,sign-Z*0.069*s+h+cap*s,BLACK,X*s)
		for i in 9:
			for j in 2:
				if (i+j)%2:
					continue
				var p := a+Z*0.034*j*(-s)+Z*s*0.004
				var l := p+X*(i-4)*0.063+Y*(0.063+j*0.052)
				g.face(l-X*0.031,l+X*0.031,l+X*0.031+Y*0.051-Z*s*0.019,
					l-X*0.031+Y*0.051-Z*s*0.019,BLACK,Z*s)
		# Two rows of checkers between the wheel arches.
		for j in 2:
			var w := length/21.0
			var center := X*s*(width+0.015)+Y*(waist-0.342+j*0.076)-Z*0.064
			for i in 21:
				var q := center+Z*(i-10)*w
				var z := Z*w*0.5
				var y := Y*0.038
				g.face(q-z-y,q+z-y,q+z+y,q-z+y,BLACK if (i+j)%2 else Color("dfd8b9"),X*s)
	g.box(sign+h,Vector3(0.627,0.023,0.146),BLACK)


static func roadster(g: Geometry, width: float, waist: float, roof: float,
	windscreen: float, roof_front: float, paint: Color) -> void:
	var bottom := Vector3(0,waist+0.03,windscreen)
	var header := Vector3(0,roof-0.04,roof_front)
	var lo := X*(width-0.082)
	var hi := X*(width-0.199)
	var plane := (header-bottom).normalized()
	var n := Vector3(0,plane.z,-plane.y)
	var index := g.point(bottom-lo,n,Color("233647"),Vector2(0,-1))
	g.point(bottom+lo,n,Color("233647"),Vector2(0,-1))
	g.point(header+hi,n,Color("354654"),Vector2(1,-1))
	g.point(header-hi,n,Color("354654"),Vector2(1,-1))
	g.join(index,index+1,index+2,index+3)
	g.tube(bottom-lo,bottom+lo,0.039,0.039,BLACK,8,Geometry.RUBBER,true)
	g.tube(header-hi,header+hi,0.043,0.043,paint,8,Geometry.PAINT,true)
	var center := Vector3(0,waist+0.039,0.043)
	g.box(center,Vector3(1.391,0.056,1.713),BLACK)
	g.box(center+Z*0.753+Y*0.051,Vector3(1.408,0.086,0.307),Color("292824"),Geometry.RUBBER)
	for side: float in [-1.0,1.0]:
		g.tube(bottom+lo*side,header+hi*side,0.043,0.037,paint,9,Geometry.PAINT,true)
		var seat := center+X*side*0.35+Z*0.343
		g.box(seat+Y*0.083,Vector3(0.482,0.182,0.139),Color("332e2b"),Geometry.RUBBER)
		g.tube(seat+Y*0.143-X*0.096,seat+Y*0.143+X*0.096,0.115,0.115,BLACK,10,Geometry.RUBBER,true)
		g.tube(center+lo*side-Z*0.846,center+lo*side+Z*0.807,0.036,0.036,paint,8,Geometry.PAINT)
	# The open car exposes the driver above the door sill, even in profile.
	var driver := center-X*0.351+Z*0.161
	var coat := Color("273240")
	var skin := Color("92634e")
	var hair := Color("34271e")
	var chin := driver+Y*.178-Z*.049
	g.tube(driver-Y*.057,driver+Y*.114,.151,.171,coat,11,Geometry.MATTE,true)
	g.tube(driver-X*.164+Y*.106,driver+X*.164+Y*.106,.071,.071,coat,8,Geometry.MATTE,true)
	g.tube(driver+Y*.119,chin+Y*.049+Z*.041,.068,.047,skin,9)
	g.tube(chin,chin+Y*.053,.048,.089,skin,12,Geometry.MATTE,true)
	g.tube(chin+Y*.053,chin+Y*.139+Z*.012,.089,.096,skin,12)
	g.tube(chin+Y*.138,chin+Y*.19+Z*.012,.098,.082,hair,12)
	g.tube(chin+Y*.19+Z*.012,chin+Y*.211+Z*.015,.082,.047,hair,12,Geometry.MATTE,true)
	g.tube(chin+Y*.07+Z*.055,chin+Y*.159+Z*.041,.058,.082,hair,9)
	g.tube(chin+Y*.107-Z*.083,chin+Y*.078-Z*.108,.009,.015,skin,6,Geometry.MATTE,true)
	var hub := driver-Z*.421+Y*.067
	var up := (Y-Z*.432).normalized()
	var normal := X.cross(up)
	g.disk(hub,normal,.062,BLACK,12,Geometry.RUBBER)
	for j in 12:
		var a := j*TAU/12.
		var b := (j+1)*TAU/12.
		var from := hub+(X*cos(a)+up*sin(a))*.133
		var to := hub+(X*cos(b)+up*sin(b))*.133
		g.tube(from,to,.013,.013,BLACK,5,Geometry.RUBBER)
		if j in [0,6,9]:
			g.tube(hub,from,.019,.013,BLACK,5,Geometry.RUBBER)
	for side: float in [-1.,1.]:
		var arm := driver+X*side*.171+Y*.106
		var elbow := arm-Z*.181-Y*.091
		var hand := hub+X*side*.126+up*.038
		g.tube(arm,elbow,.064,.048,coat,7)
		g.tube(elbow,hand+Z*.031,.048,.033,coat,7)
		g.tube(hand+Z*.044,hand-Z*.022,.038,.031,skin,8,Geometry.MATTE,true)
		g.disk(chin+Y*.091+X*side*.094,X*side,.019,skin,6)
		g.tube(chin+Y*.113+X*side*.042-Z*.087,chin+Y*.113+X*side*.02-Z*.089,.006,.006,hair,5)
