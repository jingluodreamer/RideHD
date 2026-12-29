extends RefCounted
## Silhouettes for the five challenge routes. Coordinates are metres.
const Tour := preload("res://tour.gd")
const G := preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LAMP := G.GLASS
const WALL := Vector2(.72,-9.)
const CLIFF := Vector2(.85,-6.)
const STONE := Color("caa67e")
const BROWN := Color("613629")
const IVORY := Color("ffeacd")
const RED := Color("bc301e")
const GOLD := Color("ffbf4e")
const GLASS := Color("164563")
const SLATE := Color("243549")
const STEEL := Color("778092")
const BLUE := Color("4389ae")
const IRON := Color("212b32")

static func build(g: G, kind: String, v: int) -> void:
	match kind:
		"clock": _clock(g)
		"terrace": _terrace(g,v)
		"tower_bridge": _towers(g)
		"bus": _bus(g)
		"spire": _spire(g)
		"halo": _halo(g)
		"glass": _glass(g,v)
		"sail": _sail(g)
		"torii": _torii(g)
		"pagoda": _pagoda(g)
		"lantern": _lantern(g)
		"basalt": _basalt(g,v)
		"caldera": _caldera(g,v)
		"post": _post(g)
		"bairro": _bairro(g,v)
		"granite": _granite(g,v)
		"tramway": _tramway(g)
		_: push_error("Unknown challenge landmark "+kind)

static func _roof(g: G, base: Vector3, width: float, top: float, h: float, tint: Color) -> void:
	for d: Vector3 in [X,-X,Z,-Z]:
		var right := Y.cross(d)
		var a := base+(d-right)*width
		var b := base+Y*h+(d-right)*top
		var c := base+Y*h+(d+right)*top
		var f := base+(d+right)*width
		g.face(a,b,c,f,tint,(f-a).cross(b-a).normalized())

static func _clock(g: G) -> void:
	g.box(Y*12.6,Vector3(6.6,30.,6.6),STONE,WALL)
	for x: float in [-1.,1.]:
		for z: float in [-1.,1.]:
			var at := Vector3(3.47*x,0,3.47*z)
			g.box(at+Y*12.2,Vector3(.66,29.6,.66),IVORY)
			g.tube(at+Y*27.,at+Y*32.,.41,.01,SLATE,6)
	for h: float in [6.,12.,18.,20.,26.7,27.3]:
		g.box(Y*h,Vector3(7.6,.38,7.6),IVORY,G.MATTE,.59)
	g.box(Y*23.35,Vector3(7.01,6.,7.01),BROWN)
	for axis: Vector3 in [X,-X,Z,-Z]:
		var right := Y.cross(axis)
		var face := axis*3.53+Y*23.38
		g.disk(face,axis,2.86,GOLD,32,LAMP,1.53)
		g.disk(face+axis*.036,axis,2.61,IVORY,32,LAMP,2.)
		for i in 12:
			var a := i*PI/6.
			var d := cos(a)*Y+sin(a)*right
			g.tube(face+d*2.08+axis*.1,face+d*2.56+axis*.1,.095,.095,IRON,5)
		g.tube(face+axis*.13,face+axis*.13+Y*2.12+right*.94,.105,.073,IRON)
		g.tube(face+axis*.18,face+axis*.18+Y*.59-right*1.39,.141,.103,IRON)
	_roof(g,Y*27.5,3.62,1.88,5.,SLATE)
	g.box(Y*33.65,Vector3(3.62,2.4,3.62),STONE,WALL,.38)
	_roof(g,Y*34.85,2.24,.08,8.1,SLATE)
	g.tube(Y*42.,Y*45.,.21,.032,GOLD)

static func _terrace(g: G, v: int) -> void:
	var h := 10.+v*2.46
	var brick: Color = [Color("8e4232"),Color("c5855b"),Color("926659"),STONE][v]
	g.box(Y*(h*.5-1.),Vector3(13.81,h+2.,9.65),brick)
	_roof(g,Y*h,7.,4.7,2.1,SLATE)
	for x in 5:
		var dx := (x-2)*2.62
		g.box(Vector3(dx,h*.5,4.89),Vector3(.21,h,.23),STONE)
		if x%2==0:
			g.box(Vector3(dx,h+2.36,-2.),Vector3(.85,3.12,1.1),brick)
		for j in 3+v:
			var p := Vector3(dx+.97,1.72+j*2.52,4.89)
			g.box(p,Vector3(1.15,1.72,.16),GOLD if (j+x+v)%4 else GLASS,LAMP,.92)
			g.box(p+Y*.02+Z*.1,Vector3(1.16,.075,.06),BROWN)
			g.box(p-Y*.89,Vector3(1.37,.16,.59),IVORY)
	for y: float in [3.2,h]:
		g.box(Vector3(0,y,4.94),Vector3(14.,.28,.69),IVORY)

static func _towers(g: G) -> void:
	for s: float in [-1.,1.]:
		var foot := X*s*11.92
		g.box(foot+Y*10.,Vector3(5.62,24.,7.),STONE,WALL)
		_roof(g,foot+Y*22.,3.46,.24,7.72,SLATE)
		for x: float in [-1.,1.]:
			for z: float in [-1.,1.]:
				var p := foot+Vector3(x*2.42,0.,z*3.1)
				g.box(p+Y*11.6,Vector3(.81,24.1,1.09),IVORY)
				g.tube(p+Y*23.,p+Y*26.,.69,.05,SLATE,6)
		for h: float in [5.,14.2,21.21]:
			g.box(foot+Y*h,Vector3(5.78,.42,7.69),IVORY)
		for j in 3:
			g.box(foot+Z*3.64+Vector3((j-1)*1.13,17.34,0.),Vector3(.76,3.81,.12),GOLD,LAMP,1.31)
	for h: float in [6.5,9.,16.,18.]:
		g.box(Y*h,Vector3(19.4,.32,3.4),BLUE,G.STEEL,.65)
	for s: float in [-1.,1.]:
		for j in 13:
			var a := X*(-9.5+j*1.46)+Z*1.56*s
			g.tube(a+Y*6.47,a+X*1.46+Y*8.96,.145,.145,BLUE,6,G.MATTE,false,.71)
			g.tube(a+Y*9.,a+X*1.46+Y*6.58,.132,.132,IVORY,6)
	g.box(Y*17.,Vector3(19.,1.83,3.1),STONE,WALL)

static func _bus(g: G) -> void:
	g.box(Y*2.35,Vector3(2.61,3.89,10.43),RED,G.PAINT,.46)
	for y: float in [1.65,3.43]:
		g.box(Y*y,Vector3(2.68,1.09,10.48),GLASS,LAMP,.65)
		for i in 7:
			g.box(Vector3(0,y,-4.87+i*1.61),Vector3(2.75,1.11,.1),IRON)
	for x: float in [-1.,1.]:
		for z: float in [-3.52,2.92]:
			g.tube(Vector3(x,.56,z),Vector3(x*1.4,.56,z),.55,.55,IRON,12,G.RUBBER,true)
		g.box(Vector3(x,.73,5.27),Vector3(.42,.22,.14),IVORY,LAMP,2.1)
	g.box(Y*2.54+Z*5.24,Vector3(2.38,.39,.09),IRON)

static func _halo(g: G) -> void:
	# Two offset gold arches. At road level even the narrower arch is
	# outside the sidewalk, leaving an unobstructed four-lane opening.
	for i in 32:
		var a := -.34+(PI+.68)*i/32.
		var b := -.34+(PI+.68)*(i+1)/32.
		var p := Vector3(14.6*cos(a),3.44+10.7*sin(a),-1.78)
		var q := Vector3(14.6*cos(b),3.44+10.7*sin(b),-1.78)
		var u := Vector3(15.6*cos(a),3.68+12.*sin(a),1.33)
		var w := Vector3(15.6*cos(b),3.68+12.*sin(b),1.33)
		g.tube(p,q,.63,.63,GOLD,7,G.STEEL,false,.43)
		g.tube(u,w,.74,.74,GOLD,7,G.STEEL,false,.39)
		g.tube(p,w,.19,.19,IVORY,6,LAMP,false,1.15)
		g.tube(p,u,.22,.22,GOLD,6,G.STEEL)
		g.tube(u+Z*.72,w+Z*.72,.13,.13,IVORY,6,LAMP,false,2.28)

static func _spire(g: G) -> void:
	# Receding wings rotate about a slim central core.
	g.tube(-Y*4.,Y*101.,5.6,.65,BLUE,14,G.GLASS)
	for wing in 9:
		var a := PI*.415*wing
		var at := Vector3(cos(a),0,sin(a))*(7.7-.48*wing)
		var h := 21.+wing*8.63
		var r := 5.86-.31*wing
		g.tube(at-Y*3.,at+Y*h,r,r*.79,GLASS if wing%2 else BLUE,12,G.GLASS,true)
		for j in 1+int(h/3.):
			var f := j*2.97
			var radius := r*(1.-.21*f/h)+.11
			g.tube(at+Y*f,at+Y*(f+.21),radius,radius,IVORY,12,G.STEEL)
		g.tube(at+Y*h,at+Y*(h+3.42),r*.77,r*.45,IVORY,12,G.STEEL,true)
	g.tube(Y*100.,Y*122.,.71,.055,IVORY,8,G.STEEL)
	g.tube(Y*122.,Y*122.87,.25,.24,GOLD,8,LAMP,true,3.)

static func _glass(g: G, v: int) -> void:
	var h := 26.+16.*v
	var surface := Color("548ea3") if v%2 else Color("507699")
	g.box(Y*(h*.5-2.4),Vector3(14.53,h+4.8,12.),surface,Vector2(.32,-24.))
	g.box(Y*h,Vector3(14.96,1.58,13.2),IVORY)
	g.box(Y*(h*.5),Vector3(16.,h,6.),surface.darkened(.25),Vector2(.32,-24.))
	for i in int(h/2.86):
		g.box(Y*(i*2.86+.72),Vector3(14.65,.31,12.28),IVORY)
	for s: float in [-1.,1.]:
		g.box(X*(s*6.95)+Y*h*.5,Vector3(.37,h+3.,12.7),IVORY)
		g.tube(X*6.95*s+Y*h,X*2.98*s+Y*(h+6.),.24,.2,IVORY)
	g.box(Y*3.4,Vector3(15.6,.6,14.),GOLD,G.STEEL)

static func _sail(g: G) -> void:
	var tip := Y*51.
	var last:=Vector3.ZERO
	g.tube(-Y*3.,Y*8.,7.2,10.4,IVORY,24,G.MATTE,true)
	for j in 14:
		var t:=j/13.
		var arc:=X*(13.7*sin(t*PI*.89)-4.*t)+Y*(6.+38.*t)
		if j:
			for side: float in [-1.,1.]:
				var a:=last+Z*side*(6.2-3.*t)
				var b:=arc+Z*side*(6.2-3.*t)
				g.tube(a,b,.61,.62,IVORY)
				g.face(Vector3(-4.,last.y,a.z),Vector3(-4.,arc.y,b.z),b,a,BLUE,Z*side,G.GLASS)
			g.box(Vector3((arc.x-4.)*.5,arc.y,0.),Vector3(maxf(.4,arc.x+4.),.32,13.-5.5*t),IVORY)
		last=arc
	for side: float in [-1.,1.]:
		g.tube(-X*5.4+Z*side*6.,tip-X*4.,.82,.34,IVORY)
	g.tube(Y*39.-X*6.,Y*39.9-X*6.,6.4,6.17,IVORY,24,G.MATTE,true)

static func _torii(g: G) -> void:
	for side: float in [-1.,1.]:
		g.tube(X*6.41*side-Y*.82,X*6.16*side+Y*7.7,.52,.43,RED,12)
		g.tube(X*6.41*side-Y*.41,X*6.37*side+Y*1.16,.6,.57,IRON,12)
		g.box(Vector3(6.13*side,7.65,0.),Vector3(1.68,.4,1.21),SLATE)
	g.box(Y*6.13,Vector3(15.59,.44,.5),RED)
	g.box(Y*7.61,Vector3(16.25,.57,.91),RED)
	g.box(Y*6.83,Vector3(.9,1.37,.65),BROWN)
	g.box(Y*6.87+Z*.35,Vector3(.56,.88,.11),GOLD)
	g.box(Y*8.07,Vector3(12.66,.48,1.18),IRON)
	for s: float in [-1.,1.]:
		g.tube(X*s*6.+Y*8.07,X*s*9.16+Y*8.64,.42,.51,IRON,9,G.MATTE,true)

static func _pagoda(g: G) -> void:
	g.box(-Y*1.14,Vector3(13.,4.,13.),STEEL)
	for floor_id in 5:
		var w:=8.-floor_id*.67
		var base:=Y*(.77+floor_id*4.61)
		g.box(base+Y*2.5,Vector3(1.36*w,5.25,1.36*w),IVORY)
		g.box(base+Y*.51,Vector3(w*1.55,.31,w*1.55),RED)
		for axis: Vector3 in [X,-X,Z,-Z]:
			var right:=Y.cross(axis)
			var edge:=base+axis*w*.70
			for k in range(-2,3):
				var at:=edge+right*k*.29*w
				g.box(at+Y*1.82,Vector3(.31,3.84,.31),RED)
			g.tube(edge-right*w*.76+Y*1.1,edge+right*w*.76+Y*1.1,.14,.14,RED,5)
			var corner:=base+(right+axis)*(w+.68)+Y*4.27
			g.tube(base+(right+axis)*(w-.86)+Y*3.38,corner,.27,.16,SLATE,6)
		_roof(g,base+Y*3.56,w,.41*w,2.44,SLATE)
	g.tube(Y*24.1,Y*31.8,.32,.064,GOLD,8)
	for i in 8:
		g.tube(Y*(25.+.59*i),Y*(25.23+.59*i),.71-i*.043,.63-i*.043,SLATE,8)

static func _lantern(g: G) -> void:
	g.box(Y*.47,Vector3(.43,1.81,.43),STEEL)
	g.box(Y*1.33,Vector3(.82,.13,.82),BROWN)
	g.box(Y*1.75,Vector3(.64,.78,.64),GOLD,LAMP,2.68)
	for s: float in [-1.,1.]:
		for d: float in [-1.,1.]:
			g.box(Vector3(.31*s,1.73,.31*d),Vector3(.06,.78,.06),BROWN)
	_roof(g,Y*2.14,.58,.18,.49,IRON)
	g.tube(Y*2.52,Y*2.92,.17,.061,GOLD,6)

static func _basalt(g: G, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 734254+v*41
	for i in 13:
		var angle := 2.4*i
		var p := (cos(angle)*X+sin(angle)*Z)*sqrt(i)*1.49
		var top := 2.94+(3.31-.25*i)*rng.randf_range(1.2,3.72)
		var color := Color("384258").lerp(Color("6e7483"),rng.randf())
		g.tube(p-Y*4.8,p+Y*top,1.62,1.29,color,6,CLIFF,true)
		g.disk(p+Y*(top+.07),Y,1.29,Color("b8c8d2"),6)

# Individual radial spurs continue down into the water or below the
# gravel. The asymmetric crest keeps the skyline clear of a hard rim.
static func _massif(g: G, v: int, lava: bool) -> void:
	var h := 26.+v*2.74 if lava else 39.+v*7.66
	var low := -8. if lava else -39.
	var last := PackedVector3Array()
	var sections := 38
	for row in 14:
		var t := row/13.
		var ring := PackedVector3Array()
		for j in sections:
			var a := j*TAU/sections
			var ridge := 1.+.081*sin(a*5.+v)+.061*cos(a*9.+t*2.)+.044*sin(a*16.+v+t)
			var radius := 5.9+31.*pow(1.-t,1.62) if lava else 19.7*pow(maxf(.0,1.-pow(t,5.)),.33)+.15
			var y := lerpf(low,h,t)+(.71*sin(4.*a+v)+.55*cos(9.*a+row*.61))*t
			ring.append(Vector3(cos(a)*radius*ridge+(3.7*t*t if lava else 6.84*t),y,sin(a)*radius*ridge))
		if row>0:
			for j in sections:
				var k := (j+1)%sections
				var normal := (ring[j]-last[j]).cross(last[k]-last[j]).normalized()
				var tint := Color("495063") if lava else Color("776856")
				var finish := Vector2(.84,-25. if lava else -26.)
				var first := g.positions.size()
				g.face(last[j],ring[j],ring[k],last[k],tint,normal,finish)
				if not lava:
					for vertex in range(first,first+4):
						var p := g.positions[vertex]
						var outward := Vector3(p.x-2.9,normal.y*18.,p.z)
						g.normals[vertex] = (outward.normalized()+normal*.34).normalized()
		last = ring
	if lava:
		g.disk(X*3.7+Y*(h-.72),Y,6.3,RED,22,Vector2(.72,-22.),3.6)

static func _caldera(g: G, v: int) -> void:
	_massif(g,v,true)

static func _post(g: G) -> void:
	g.box(Y*.57,Vector3(.19,1.79,.19),GOLD)
	g.box(Y*1.21,Vector3(.2,.32,.2),IRON)
	g.box(Y*1.24+Z*.11,Vector3(.16,.14,.04),IVORY,LAMP,3.64)

static func _bairro(g: G, v: int) -> void:
	var palette := [Color("f27d54"),Color("319fbd"),Color("fac15c"),Color("71c1a1"),Color("efe3ae"),Color("db6680")]
	# Facing the road. The back rows step uphill, on solid foundations.
	for tier in 3:
		for col in 3:
			var i := tier*3+col
			var h := 4.63+tier*4.21+1.09*((i*7+v)%4)
			var p := X*((col-1)*4.64+tier*.68)-Z*(tier*4.93)
			var wall: Color = palette[(v+i*5)%6]
			g.box(p+Y*(h*.5-2.5),Vector3(4.53,h+5.,4.9),wall)
			g.box(p+Y*h,Vector3(4.79,.21,5.21),IVORY)
			for x: float in [-1.,1.]:
				g.box(p+Vector3(x*1.07,h-1.44,2.49),Vector3(1.18,1.36,.1),GLASS)
				g.box(p+Vector3(x*1.07,h-2.17,2.51),Vector3(1.47,.11,.29),IVORY)
			if i%2==0:
				g.tube(p+Y*h,p+Y*(h+1.14),.77,.8,BLUE,8,G.MATTE,true)
			if tier==0:
				g.box(p+Y*1.25+Z*2.48,Vector3(1.4,2.5,.1),BROWN)
				g.box(p+Y*2.49+Z*2.78,Vector3(1.76,.15,.92),IVORY)
				g.box(p+Y*(h-2.36)+Z*2.85,Vector3(4.11,.16,1.06),IVORY)
				g.box(p+Y*(h-1.55)+Z*3.38,Vector3(4.12,.09,.11),IRON)
				for bar in 9:
					g.box(p+Vector3((bar-4)*.48,h-1.94,3.38),Vector3(.062,.83,.074),IRON)
				for x: float in [-1.,1.]:
					g.box(p+Vector3(x*1.07,h-1.39,2.54),Vector3(.071,1.42,.064),IVORY)
					g.box(p+Vector3(x*1.07,h-.64,2.74),Vector3(1.53,.13,.72),wall.darkened(.3))

static func _granite(g: G, v: int) -> void:
	_massif(g,v,false)
	for i in 8:
		var dir := Vector3(sin(i*1.84),0.,cos(i*1.84))
		var p := dir*(18.+.8*(i%4))
		g.tube(p-Y*22.,p+Y*(9.+i%3*3.07),7.31,2.1,Color("486245"),10,CLIFF,true)

static func _tramway(g: G) -> void:
	var steel := Color("52626d")
	for s: float in [-1.,1.]:
		g.tube(Vector3(-47.,9.084,s),Vector3(47.,19.236,s),.068,.068,IRON,6)
		var station := X*(47.*s)+Y*(14.16+5.076*s)
		g.tube(X*47.*s-Y*38.,station,.99,.67,steel,8)
		g.box(station-Y*1.32,Vector3(5.6,3.13,5.),IVORY)
		g.box(station-Y*.97,Vector3(5.81,1.16,5.2),GLASS)
		g.box(station+Y*.49,Vector3(6.1,.47,5.55),GOLD)
		var p := X*10.56*s
		var top := p+Y*(14.16+1.14*s)
		g.tube(p-Y*3.,top,.49,.27,steel,9)
		g.box(top,Vector3(.99,.5,3.),steel)
	var cabin:=Vector2(.38,-23.)
	g.box(Y*11.98,Vector3(3.64,2.81,2.45),GOLD,cabin)
	g.box(Y*12.27,Vector3(3.7,1.45,2.52),GLASS,cabin)
	g.box(Y*13.41,Vector3(3.9,.22,2.61),IVORY,cabin)
	for s: float in [-1.,1.]:
		g.box(Vector3(s*1.45,12.29,0.),Vector3(.11,1.53,2.56),GOLD,cabin)
		g.tube(Vector3(0.,13.,s),Vector3(0.,14.24,s),.11,.11,IRON,5,cabin)

# Roadside shares the scrolling-section cache with the original courses.
static func place(scene: Node3D, route: int, tile: int, i: int, side: int, n: int, x: float, v: int, size: float, rot: float) -> void:
	var at := side/Tour.LATERAL
	var toward := -side*PI*.5
	match route:
		Tour.LONDON:
			var zone := posmod(tile,298)
			if Tour.city_bridge(route,tile):
				scene._guard(i,side,"parapet")
				if side>0 and zone in [78,117]:
					scene._put("@tower_bridge",i,0.,0)
				if tile%5==0:
					scene._put("lamp",i,x+at*1.85,int(side<0))
				if n%6==0:
					scene._put("@terrace",i,x+at*65.,v,1.95,-3.,toward)
				return
			var plaza := side<0 and ((zone>=10 and zone<=36) or (zone>=140 and zone<=170))
			if plaza and zone in [33,163]:
				scene._put("@clock",i,x+at*15.16,0,.89)
			if n%3==0:
				scene._put("@terrace",i,x+at*(25. if plaza else 12.6),v,1.,0.,toward)
			if n%5==0:
				scene._put("@terrace",i,x+at*41.,v+1,1.66,-1.5,toward)
			if tile%81==19 and side>0:
				scene._put("@bus",i,x+at*4.43,0)
			elif n%7==0 and not plaza:
				scene._put("lamp",i,x+at*1.82,int(side<0))
			elif n%9==0:
				scene._put("bush",i,x+at*3.,v,size,.04,rot)
		Tour.DUBAI:
			var zone := posmod(tile,209)
			var open := (side>0 and zone>=12 and zone<=54) or (side<0 and zone>=66 and zone<=104)
			if zone in [19,20,21,22,23]:
				if side>0 and zone==21:
					scene._put("@halo",i,0.,0)
				return
			if side>0 and zone==44:
				scene._put("@spire",i,x+at*36.,0,.73)
			if side<0 and zone==96:
				scene._put("@sail",i,x+at*29.,0,1.13,0.,.51)
			if not open and n%4==0:
				scene._put("@glass",i,x+at*(17.+v*.75),v,1.,0.,toward)
			if n%6==0:
				scene._put("@glass",i,x+at*54.,v+1,1.19,-1.,toward)
			if n%3==1:
				scene._put("palm",i,x+at*3.43,v,size,.06,rot)
			elif n%5==1:
				scene._put("lamp",i,x+at*1.82,int(side<0))
		Tour.KYOTO:
			var zone := posmod(tile,117)
			var open := side<0 and zone>=12 and zone<=39
			if side>0 and zone in [18,52,81]:
				scene._put("@torii",i,0.,0)
			if side<0 and zone==34:
				scene._put("@pagoda",i,x+at*19.,0,1.16,0.,.23)
			if n%4==0:
				scene._put("@lantern",i,x+at*2.72,0,1.,.04)
			if not open and n%2==0:
				scene._put("oak",i,x+at*6.82,v,size*1.21,-.34,rot)
			elif n%2==1:
				scene._put("bush",i,x+at*4.21,v,size,.03,rot)
			if n%4==1:
				scene._put("oak",i,x+at*(36. if open else 14.),v+1,size*1.87,1.4,rot)
		Tour.ICELAND:
			var zone := posmod(tile,149)
			if side<0 and zone==38:
				scene._put("@caldera",i,x+at*63.,v,1.42,-1.,rot)
			if n%3==0 and (side>0 or zone<7 or zone>45):
				scene._put("@basalt",i,x+at*(11.92+.92*v),v,size,-1.5,rot)
			if n%3==1:
				scene._put("rock",i,x+at*4.48,v,size,-.24,rot)
			if tile%4==0:
				scene._put("@post",i,x+at*1.85,0)
		Tour.RIO:
			if side<0:
				if posmod(tile,135)==37:
					scene._put("@granite",i,x+at*51.,v,1.1,-11.,rot)
				if tile%6==1:
					scene._put("palm",i,x+at*4.3,v,size,-.06,rot)
			else:
				if posmod(tile,121)==23:
					scene._put("@tramway",i,0.,0)
				if n%3==0:
					scene._put("@bairro",i,x+at*9.79,v,.97,.51,toward)
				if n%5==1:
					scene._put("@bairro",i,x+at*26.,v+1,1.61,6.48,toward)
				if n%4==2:
					scene._put("palm",i,x+at*4.32,v,size,-.14,rot)
