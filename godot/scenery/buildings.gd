extends RefCounted

const Geometry = preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const MATTE := Geometry.MATTE
const BRICK := Vector2(0.88,-1.0)
const WOOD := Vector2(0.84,-2.0)
const PLASTER := Vector2(0.86,-3.0)
const PAINT := Geometry.PAINT
const STEEL := Geometry.STEEL
const GLASS := Geometry.GLASS
const CREAM := Color("dbcdaa")
const WHITE := Color("e2e0cf")
const FRAME := Color("3b4343")
const SHADOW := Color("222728")
const STRUT := Color("717879")
const MASONRY := Color("877b69")
const COPPER := Color("647d73")

var g: Geometry
var urban := false
var rng := RandomNumberGenerator.new()


func build(kind: String, v: int, solid: Geometry) -> void:
	g = solid
	urban = kind in ["shop","block"]
	rng.seed = 4771*v+kind.hash()
	match kind:
		"shop": shop(v)
		"block": city(v)
		"house": bungalow(v)
		"barn": barn(v)
		"tower": water_tower(v)


func r(low: float, high: float) -> float:
	return rng.randf_range(low,high)


# Local facade coordinates keep the same frame proportions on street fronts,
# side windows and rear doors. Outward normals are always horizontal.
func panel(p: Vector3, n: Vector3, w: float, h: float, color: Color, finish := MATTE) -> void:
	var dx := Y.cross(n)*w*0.5
	var dy := Y*h*0.5
	g.face(p-dx-dy,p-dx+dy,p+dx+dy,p+dx-dy,color,n,finish)


func ledge(p: Vector3, n: Vector3, w: float, h: float, d: float, color: Color, finish := MATTE) -> void:
	g.box(p,Y.cross(n).abs()*w+Y*h+n.abs()*d,color,finish)


func pane(p: Vector3, n: Vector3, w: float, h: float, c: Color, divided := true, rich := false) -> void:
	var right := Y.cross(n)
	var a := right*w*0.5
	var b := Y*h*0.5
	# A negative first UV marks a window. Its four corners carry the opening
	# size in metres and the room seed. Urban windows use the upper half
	# of the blue channel to select the streetscape reflection.
	var glass := Color(w/8.,h/4.,r(0.,0.49)+(0.5 if urban else 0.))
	var recess := p+n*0.037
	panel(p+n*0.016,n,w+0.196,h+0.192,c*0.86)
	panel(p+n*0.027,n,w+0.084,h+0.081,SHADOW)
	var j := g.point(recess-a-b,n,glass,Vector2(-2.,0.))
	g.point(recess-a+b,n,glass,Vector2(-2.,1.))
	g.point(recess+a+b,n,glass,Vector2(-1.,1.))
	g.point(recess+a-b,n,glass,Vector2(-1.,0.))
	g.join(j,j+1,j+2,j+3)
	if divided:
		var m := recess+n*0.013
		panel(m,n,0.042,h,c)
		panel(m+Y*h*0.086,n,w,0.048,c)
	if rich:
		ledge(p-b-Y*0.087+n*0.067,n,w+0.337,0.11,0.235,c)
		ledge(p+b+Y*0.093+n*0.059,n,w+0.352,0.126,0.213,c)
		for side: float in [-1.0,1.0]:
			ledge(p+(a+right*0.055)*side+n*0.047,n,0.084,h+0.16,0.094,c)


func canopy(p: Vector3, n: Vector3, w: float, reach: float, shade: Color, stripes: bool) -> void:
	var right := Y.cross(n)
	var pieces := ceili(w/0.41) if stripes else 1
	var delta := right*w/pieces
	var lip := n*reach-Y*reach*0.42
	var pitch := (Y+n*0.42).normalized()
	for i in pieces:
		var a := p-right*w*0.5+delta*i
		var b := a+delta
		var tint := shade if i%2==0 else CREAM
		g.face(a,b,b+lip,a+lip,tint,pitch)
		g.face(a+lip,b+lip,b+lip-Y*0.23,a+lip-Y*0.23,tint*0.84,n)
	for s: float in [-1.0,1.0]:
		var a := p+right*s*w*0.5
		var tip := a+lip
		var j := g.point(a,right*s,shade)
		g.point(tip,right*s,shade)
		g.point(a-Y*reach*0.42,right*s,shade)
		g.join(j,j+1,j+2)
		g.tube(a-Y*(0.22+reach*0.42),tip-Y*0.179,0.019,0.019,FRAME,5,STEEL)


func storefront(p: Vector3, n: Vector3, w: float, accent: Color, striped: bool) -> void:
	var across := Y.cross(n)
	panel(p+Y*1.53+n*0.014,n,w,2.99,FRAME)
	ledge(p+Y*0.139+n*0.14,n,w+0.151,0.283,0.387,MASONRY)
	for s: float in [-1.0,1.0]:
		var span := (w-2.05)*0.5
		var q := p+across*s*(1.009+span*0.5)+n*0.021
		pane(q+Y*1.617,n,span-0.192,2.338,FRAME,false)
		ledge(q+Y*0.391+n*0.051,n,span,0.121,0.178,STRUT,STEEL)
		ledge(q+Y*1.56+n*0.059,n,0.077,2.297,0.061,STRUT,STEEL)
		ledge(q+Y*2.447+n*0.057,n,span,0.071,0.065,STRUT,STEEL)
		var door := p+across*s*0.476+n*0.039
		pane(door+Y*1.549,n,0.838,2.301,STRUT,false)
		ledge(door+Y*1.201-across*s*0.324+n*0.099,n,0.048,0.483,0.112,CREAM,STEEL)
	canopy(p+Y*3.167+n*0.014,n,w+0.232,1.053,accent,striped)


func roll_door(p: Vector3, n: Vector3, w: float, h: float, c: Color) -> void:
	var right := Y.cross(n)
	panel(p+n*0.018+Y*h*0.5,n,w+0.193,h+0.132,SHADOW)
	panel(p+n*0.027+Y*h*0.5,n,w,h-0.091,c,STEEL)
	for i in 8:
		panel(p+n*0.041+Y*(0.13+h*i/8.0),n,w,0.031,c*0.63,STEEL)
	for i in 4:
		var center := p+Y*h*0.704+n*0.022+right*(i-1.5)*w*0.238
		panel(center+n*0.038,n,w*0.216,0.344,FRAME)
		panel(center+n*0.042,n,w*0.192,0.287,Color("253740"),GLASS)
	ledge(p+n*0.126+Y*h,n,w+0.326,0.173,0.296,c*0.74,STEEL)


# Double-sided roadside sign in the shape of a roadside diner's rising sun.
func beacon(p: Vector3, col: Color) -> void:
	g.tube(p-Y*1.064,p,0.073,0.073,STRUT,7,STEEL)
	g.tube(p-X*0.109,p+X*0.109,0.821,0.821,FRAME,24,STEEL)
	for s: float in [-1.0,1.0]:
		var a := p+X*0.109*s
		var n := X*s
		g.disk(a,n,0.818,CREAM,24)
		g.disk(a+n*0.009,n,0.743,col,24)
		g.disk(a+n*0.019,n,0.418,Color("ecc767"),19,MATTE,0.084)
		for i in 3:
			panel(a+Y*(-0.035-i*0.138)+n*0.027,n,1.249-i*0.097,0.077,CREAM)


func shop(v: int) -> void:
	var wall: Color = [Color("cba574"),Color("c5b596"),Color("9d6750"),Color("dad2bd")][v]
	var accent: Color = [Color("9a2c21"),Color("21605e"),Color("394454"),Color("cb6e24")][v]
	g.box(Y*1.784,Vector3(11.52,4.503,8.308),wall,BRICK if v%2==0 else PLASTER)
	g.box(Y*(-0.948),Vector3(11.595,2.699,8.382),MASONRY)
	g.box(Y*3.796,Vector3(11.62,0.274,8.422),accent)
	g.box(Y*4.067,Vector3(11.703,0.163,8.461),CREAM)
	if v%2==0:
		storefront(Vector3(-2.746,0.015,4.151),Z,4.978,accent,false)
		roll_door(Vector3(2.665,0.021,4.148),Z,4.527,3.106,Color("a6a399"))
	else:
		storefront(Vector3(0,0.011,4.151),Z,10.335,accent,true)
	for s: float in [-1.0,1.0]:
		var side := X*s*5.755
		for j in 3:
			pane(side+Y*1.76+Z*(2.691-j*2.62),X*s,1.89,1.667,CREAM,true)
		g.box(side+Y*3.47,Vector3(0.103,0.068,8.341),accent)
		g.box(Vector3(s*5.464,1.967,4.14),Vector3(0.275,3.883,0.315),accent)
	g.box(Vector3(-1.682,4.283,0.233),Vector3(2.826,0.648,1.981),STRUT,STEEL)
	g.box(Vector3(-1.682,4.637,0.233),Vector3(2.868,0.109,2.015),FRAME,STEEL)
	beacon(Vector3(-4.58,4.384,3.622),accent)


func city(v: int) -> void:
	var brick: Color = [Color("93503b"),Color("b59770"),Color("709196"),Color("c9b494")][v]
	var accent: Color = [Color("465848"),Color("803c33"),Color("273c4a"),Color("2d625d")][v]
	var stone: Color = [Color("bfab87"),Color("d6ccae"),Color("abaea8"),Color("ded4b5")][v]
	var floors: int = [3,5,7,4][v]
	var base := 3.978
	var step := 3.099
	var height := base+step*floors+0.704
	var trim := FRAME if v==2 else stone
	g.box(Y*(height*0.5-0.27),Vector3(13.829,height+0.54,11.834),brick,BRICK if v==0 else PLASTER)
	g.box(Y*0.769,Vector3(13.961,6.288,11.957),stone*0.84,PLASTER)
	g.box(Y*3.917,Vector3(14.041,0.221,12.092),trim)
	g.box(Y*(height-0.47),Vector3(14.153,0.255,12.174),trim)
	g.box(Y*(height-0.103),Vector3(14.036,0.217,12.063),trim)
	g.box(Y*(height-0.817),Vector3(13.963,0.102,11.955),trim*0.68)
	for side: float in [-1.0,1.0]:
		for n: Vector3 in [Z*side,X*side]:
			var front := n.z!=0
			var span := 13.82 if front else 11.81
			var depth := 5.916 if front else 6.914
			var columns := 5 if front else 4
			var space := (span-0.94)/columns
			var dx := Y.cross(n)
			var wall := n*depth
			for level in floors:
				var center := wall + Y*(base+step*(level+0.5))
				if v==2 or v==3:
					ledge(center-Y*1.163+n*0.047,n,span,0.239,0.149,stone)
				for i in columns:
					var point := center+dx*space*(i-(columns-1)*0.5)
					if v==2:
						pane(point,n,space-0.121,2.314,FRAME,false)
						panel(point+n*0.05-Y*0.631,n,space,0.068,STRUT,STEEL)
					else:
						pane(point,n,space*0.595,1.739,stone,v!=3,front and v==0)
			for i in columns+1:
				var p := wall + dx*space*(i-columns*0.5)
				if i==0 or i==columns or v==1 or v==2:
					var w := 0.146 if v==2 else 0.296
					ledge(p+Y*((height+base)*0.5-0.258)+n*0.069,n,w,height-base-0.528,0.196,trim)
				ledge(p+Y*1.828+n*0.105,n,0.281,4.02,0.182,stone)
			if n==Z:
				storefront(wall+n*0.059,Z,11.995,accent,v==1)
			elif n==-Z:
				roll_door(wall+n*0.059,n,5.13,3.2,STRUT)
			else:
				for i in 4:
					pane(wall+n*0.083+dx*space*(i-1.5)+Y*1.832,n,2.03,2.492,FRAME)
	if v==0:
		fire_escape(Vector3(-2.515,base,5.981),floors,step)
	elif v==3:
		for i in 3:
			var p := Vector3(-6.070+i*0.368,0.5*(height+base),6.115)
			g.box(p,Vector3(0.258,height-base+0.287-i*0.272,0.481),accent,PAINT)
	# A stepped penthouse and rooftop vents break up the skyline.
	g.box(Vector3(1.81,height+0.69,-1.712),Vector3(5.611,1.442,4.353),brick*0.844)
	g.box(Vector3(1.81,height+1.431,-1.712),Vector3(5.733,0.155,4.401),trim)
	for i in 3:
		var vent := Vector3(-4.1,height+0.448,i*2.069-2)
		g.box(vent,Vector3(1.546,0.867,1.484),STRUT,STEEL)
		g.tube(vent+Y*0.406,vent+Y*0.663,0.64,0.564,FRAME,10,STEEL,true)


func fire_escape(p: Vector3, stories: int, step: float) -> void:
	for level in stories:
		var base := p+Y*(level*step+0.399)
		g.box(base+Z*0.45,Vector3(3.36,0.084,0.91),FRAME,STEEL)
		for j in 11:
			g.box(base+Z*0.876+Y*0.511+X*(j-5)*0.326,Vector3(0.033,0.992,0.033),FRAME,STEEL)
		for y: float in [0.423,0.99]:
			g.box(base+Z*0.875+Y*y,Vector3(3.327,0.039,0.049),FRAME,STEEL)
		for s: float in [-1.0,1.0]:
			var anchor := X*s*1.492
			g.tube(base+anchor-Y*0.958,base+anchor+Z*0.791,0.033,0.033,FRAME,5,STEEL)
		if level+1<stories:
			var start := base-X*1.282+Z*0.354
			var end := base+X*1.282+Y*step+Z*0.354
			for s: float in [-1.0,1.0]:
				var offset := Z*s*0.268
				g.tube(start+offset,end+offset,0.049,0.049,FRAME,5,STEEL)
			for j in 12:
				g.box(start.lerp(end,j/12.0),Vector3(0.201,0.043,0.516),FRAME,STEEL)


func roof_panel(a: Vector3, b: Vector3, depth: float, overhang: Vector2, finish: Color, tile: bool) -> void:
	var delta := b-a
	var n := Vector3(-delta.y,delta.x,0).normalized()
	if n.y<0:
		n = -n
	var left := a-delta.normalized()*overhang.x
	var right := b+delta.normalized()*overhang.y
	var span := Z*depth
	g.face(left-span,right-span,right+span,left+span,finish,n)
	for s: float in [-1.0,1.0]:
		var v := span*s
		g.face(left+v,right+v,right+v-Y*0.159,left+v-Y*0.159,finish*0.65,Z*s)
	if tile:
		var rows := ceili(left.distance_to(right)/0.25)
		for i in rows:
			var p := left.lerp(right,i/float(rows))+n*0.018
			var q := p+delta.normalized()*0.219
			g.face(p-span,q-span,q+span,p+span,finish*r(1.035,1.21),n)
	else:
		for i in 23:
			var z := depth*(i/11.0-1.0)
			var offset := Z*z+n*0.015
			var rib := Z*0.021
			g.face(left+offset-rib,right+offset-rib,right+offset+rib,left+offset+rib,finish*1.28,n,STEEL)


func bungalow(v: int) -> void:
	var wall: Color = [Color("c8af8b"),Color("7c908c"),Color("a58964"),Color("e2d5b8")][v]
	var tiles: Color = [Color("93422a"),Color("4c5558"),Color("544b3a"),Color("a35632")][v]
	var trim := Color("e3d5b8")
	var awning := Color("34584d") if v%2==0 else Color("803929")
	g.box(Y*1.237,Vector3(10.847,3.61,7.549),wall,PLASTER)
	g.box(Y*(-2.572),Vector3(10.902,5.355,7.605),MASONRY,BRICK)
	var ridge := Y*5.136
	for s: float in [-1.0,1.0]:
		var n := X*s
		var edge := n*5.416+Y*3.014
		roof_panel(edge,ridge,4.387,Vector2(0.469,0.0),tiles,true)
		g.box(n*5.796+Y*2.814,Vector3(0.16,0.183,8.753),trim)
		var facade := Z*s*3.773
		var j := g.point(facade+Y*3.01-X*5.422,Z*s,wall*0.89,PLASTER)
		g.point(facade+Y*3.01+X*5.422,Z*s,wall*0.89,PLASTER)
		g.point(facade+ridge,Z*s,wall,PLASTER)
		g.join(j,j+1,j+2)
		var outer := n*5.421
		for i in 3:
			var p := outer+Y*1.669+Z*(i-1)*2.316
			pane(p,n,1.392,1.419,trim,true,true)
		for depth: float in [-3.714,3.714]:
			g.box(outer+Z*depth+Y*1.47,Vector3(0.144,2.98,0.17),trim)
	if v%2:
		for i in 14:
			panel(Z*3.784+Y*(0.476+i*0.169),Z,10.761,0.016,wall*0.72)
	g.box(Vector3(-3.387,3.093,-1.446),Vector3(0.772,5.041,0.851),Color("8e5942"),BRICK)
	g.box(Vector3(-3.387,5.583,-1.446),Vector3(0.964,0.223,1.006),MASONRY)
	if v%2:
		pane(Vector3(-2.967,1.682,3.772),Z,3.173,1.469,trim,true,true)
		canopy(Vector3(-2.967,2.612,3.803),Z,3.641,0.516,awning,false)
	else:
		roll_door(Vector3(-3.219,0.058,3.77),Z,3.758,2.446,trim)
	var p := Vector3(0.375,0.0,3.775)
	ledge(p+Y*1.447,Z,1.438,2.609,0.134,trim)
	panel(p+Z*0.086+Y*1.447,Z,1.184,2.377,awning)
	pane(p+Y*1.958+Z*0.085,Z,0.826,0.991,trim)
	g.disk(p+Y*1.246+X*0.447+Z*0.107,Z,0.056,CREAM,8,STEEL)
	# Shared stairs extend below grade. On flat plots only the stoop
	# and its first step show, with further treads exposed on a slope.
	ledge(p-Y*1.392+Z*0.344,Z,2.17,3.496,0.785,MASONRY,BRICK)
	for j in (15 if v%2 else 4):
		var top := 0.187-0.181*j
		var foot := p+Z*(0.869+j*0.271)
		ledge(foot+Y*(top-3.13)*0.5,Z,2.183,top+3.13,0.271,MASONRY,BRICK)
		var edge := foot+Y*(top+.014)-Z*.1355
		var reach := Z*0.285
		g.face(edge-X*1.113,edge+X*1.113,edge+X*1.113+reach,edge-X*1.113+reach,CREAM,Y)
	canopy(p+Y*2.923,Z,2.193,1.04,awning,false)
	pane(Vector3(3.192,1.663,3.772),Z,2.674,1.391,trim,true,true)
	for s: float in [-1.0,1.0]:
		g.box(Vector3(3.192+s*1.646,1.663,3.831),Vector3(0.389,1.524,0.097),awning)
	g.box(Vector3(0,3.818,3.829),Vector3(1.425,0.682,0.162),trim)
	for j in 5:
		panel(Vector3(0,3.598+j*0.109,3.925),Z,1.204,0.058,FRAME)


func barn(v: int) -> void:
	var red: Color = [Color("963b29"),Color("7f2d1e"),Color("83604b"),Color("bc7037")][v]
	var sheet := Color("606565") if v%2==0 else Color("83807a")
	var peak := Y*8.42
	g.box(Y*0.924,Vector3(9.814,6.642,12.381),red,WOOD)
	g.box(Y*(-2.034),Vector3(9.879,4.083,12.444),MASONRY,BRICK)
	# The loading apron meets the grass at the local slope.
	var sill := Z*6.218+Y*0.072
	var foot := sill+Z*5.2-Y*2.104
	var width := X*2.622
	g.face(sill-width,sill+width,foot+width,foot-width,MASONRY,Vector3(0.,5.2,2.104).normalized())
	for s: float in [-1.0,1.0]:
		var a := sill+width*s
		var b := foot+width*s
		g.face(a,b,b-Y*3.,a-Y*3.,MASONRY,X*s,BRICK)
	for s: float in [-1.0,1.0]:
		var eave := X*s*4.916 + Y*4.218
		var hip := X*s*3.628 + Y*6.956
		roof_panel(eave,hip,6.627,Vector2(0.376,0.028),sheet,false)
		roof_panel(hip,peak,6.627,Vector2(0.046,0.0),sheet,false)
		for end: float in [-1.0,1.0]:
			var face := Z*end*6.192
			g.face(face+eave,face+hip,face+peak,face+Y*4.215,red,Z*end,WOOD)
			g.tube(face+eave,face+hip,0.103,0.103,WHITE,5)
			g.tube(face+hip,face+peak,0.103,0.103,WHITE,5)
			g.box(face+X*s*4.848+Y*2.025,Vector3(0.229,4.397,0.174),WHITE)
		for j in 22:
			var p := X*s*4.916+Y*2.019+Z*(j-10.5)*0.557
			g.box(p,Vector3(0.076,4.327,0.062),red*0.852,WOOD)
		for j in 4:
			var p := X*s*4.949+Y*2.557+Z*(j-1.5)*2.94
			pane(p,X*s,1.238,1.129,WHITE,true)
		var door := Z*6.216+X*s*1.221+Y*2.008
		panel(door,Z,2.413,3.917,red*0.736,WOOD)
		for side: float in [-1.0,1.0]:
			g.box(door+X*side*1.194+Z*0.045,Vector3(0.138,4.036,0.113),WHITE)
			var d := X*1.103+Y*side*1.804
			g.tube(door-d+Z*0.083,door+d+Z*0.083,0.096,0.096,WHITE,4)
		pane(Vector3(s*3.676,2.513,6.195),Z,1.154,1.093,WHITE,true,true)
	g.box(Vector3(0,4.062,6.271),Vector3(5.185,0.177,0.153),WHITE)
	pane(Vector3(0,5.681,6.198),Z,1.704,1.64,WHITE,false,true)
	g.box(Vector3(0,7.009,6.434),Vector3(0.112,0.164,0.816),MASONRY)
	g.tube(Vector3(0,7.046,6.742),Vector3(0,6.621,6.742),0.017,0.017,FRAME,4)


func water_tower(v: int) -> void:
	var enamel: Color = [Color("8f9a99"),Color("a3967d"),Color("8c4b32"),Color("cbbea6")][v]
	var steel := Color("596163") if v%2 else Color("74594a")
	var band := Color("914731") if v!=2 else Color("e1ba88")
	var legs := 7
	var bottom := 10.721
	var tank_top := 16.901
	g.tube(-Y*0.241,Y*10.726,0.347,0.28,steel,10,STEEL)
	g.tube(Y*9.884,Y*bottom,0.916,2.626,enamel,24,PAINT)
	g.tube(Y*bottom,Y*tank_top,2.626,2.626,enamel,28,PAINT)
	g.tube(Y*tank_top,Y*18.016,2.739,0.186,steel,28,STEEL,true)
	g.tube(Y*18.02,Y*18.317,0.181,0.186,FRAME,9,STEEL,true)
	g.tube(Y*13.082,Y*13.681,2.634,2.634,band,28,PAINT)
	for y: float in [bottom,11.806,14.361,15.65,tank_top]:
		g.tube(Y*y,Y*(y+0.084),2.687,2.687,steel,28,STEEL)
	for j in legs:
		var a := Vector3(cos(TAU*j/legs),0,sin(TAU*j/legs))
		var b := Vector3(cos(TAU*(j+1)/legs),0,sin(TAU*(j+1)/legs))
		var foot := a*2.949
		var top := a*2.411+Y*bottom
		g.tube(foot,top,0.157,0.126,steel,7,STEEL)
		g.box(foot-Y*0.492,Vector3(0.633,1.768,0.633),MASONRY)
		for k in 3:
			var t := k/3.0
			var next := t+1.0/3.0
			var end := b*2.411+Y*bottom
			var p := foot.lerp(top,t)
			var q := (b*2.949).lerp(end,t)
			var h := foot.lerp(top,next)
			var i := (b*2.949).lerp(end,next)
			g.tube(p,i,0.037,0.037,steel,5,STEEL)
			g.tube(q,h,0.037,0.037,steel,5,STEEL)
			g.tube(h,i,0.067,0.067,steel,5,STEEL)
	g.tube(Y*10.812,Y*10.993,3.067,3.067,steel,28,STEEL,true)
	for j in 24:
		var a := Vector3(cos(TAU*j/24),0,sin(TAU*j/24))*3.013
		var b := Vector3(cos(TAU*(j+1)/24),0,sin(TAU*(j+1)/24))*3.013
		g.tube(a+Y*10.943,a+Y*11.983,0.024,0.024,steel,5,STEEL)
		g.tube(a+Y*11.927,b+Y*11.927,0.036,0.036,steel,5,STEEL)
	for s: float in [-1.0,1.0]:
		g.tube(Vector3(0.29*s,0.491,3.041),Vector3(0.29*s,11.892,3.041),0.041,0.041,steel,5,STEEL)
	for j in 28:
		g.box(Vector3(0,0.62+j*0.396,3.04),Vector3(0.574,0.043,0.044),steel,STEEL)
