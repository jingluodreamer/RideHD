extends RefCounted
## Local space in metres. Each model shares a single surface with its trim.
const G := preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WHITE := Color("f1f1e9")
const IVORY := Color("ffe0ad")
const SLATE := Color("233341")
const RED := Color("cb4128")
const BRICK := Color("ac4d30")
const STONE := Color("b5aba0")
const AMBER := Color("ffb640")
const PINK := Color("ff3088")
const CYAN := Color("55cdef")
const LIGHT := G.GLASS
const CLIFF := Vector2(.82,-6.)
const TRAIN := Vector2(.32,-8.)
const WALL := Vector2(.7,-9.)
const SAND := Vector2(.95,-10.)

static func build(g: G, kind: String, v: int) -> void:
	match kind:
		"pearl": _pearl(g)
		"bund": _bund(g,v)
		"embankment": _embankment(g)
		"viaduct": _viaduct(g)
		"arch": _arch(g)
		"flats": _flats(g,v)
		"pillar": _pillar(g,v)
		"beacon": _beacon(g)
		"dune": _dune(g,v)
		"flag": _flag(g,v)
		"lighthouse": _lighthouse(g)
		"villa_roof": _tile_house(g,v)
		_: push_error("Unknown landmark "+kind)

static func _globe(g: G, y: float, r: float) -> void:
	for i in 14:
		var a := PI*i/14.
		var b := PI*(i+1)/14.
		var ring := i in [5,8]
		var glass := i in [6,7]
		var col := WHITE if ring else (CYAN if glass else PINK)
		var start := g.positions.size()
		g.tube(Y*(y-cos(a)*r),Y*(y-cos(b)*r),maxf(.01,r*sin(a)),maxf(.01,r*sin(b)),col,24,LIGHT)
		for j in range(start,g.colors.size()):
			var paint := g.colors[j]
			paint.a = .58 if ring else (.24 if i%2 else .12)
			g.colors[j] = paint

static func _pearl(g: G) -> void:
	for i in 3:
		var theta := TAU*i/3.
		var axis := X*cos(theta)+Z*sin(theta)
		g.tube(axis*12.-Y*4.,axis*1.94+Y*17.,1.62,1.25,WHITE,10)
		g.tube(axis*1.8-Y*4.,axis*1.8+Y*51.,1.04,1.04,WHITE,10)
		g.box(axis*2.82+Y*30.,Vector3(.22,42.,.23),CYAN,LIGHT,2.7)
	for y: float in [25.,30.,35.,40.]:
		g.tube(Y*y,Y*(y+1.25),2.9,2.9,WHITE,18,LIGHT,true)
		g.box(Y*(y+.63),Vector3(4.04,.78,4.67),PINK,LIGHT,2.8)
	_globe(g,15.,7.3)
	_globe(g,48.,5.26)
	g.tube(Y*48.,Y*66.,1.,.45,WHITE,12)
	_globe(g,59.,2.38)
	for i in 6:
		g.box(Y*(64.+1.91*i),Vector3(.42,1.93,.42),WHITE if i%2 else PINK,LIGHT,3.6)

static func _bund(g: G, v: int) -> void:
	var h := 10.6+3.1*(v%3)
	var wall := Color("a27a65")
	g.box(Y*(h*.5-1.1),Vector3(13.3,h+2.2,8.5),wall)
	for y: float in [.44,4.25,h-.83,h]:
		g.box(Y*y,Vector3(13.83,.28,9.14),IVORY,G.MATTE,.39)
		g.box(Y*(y+.14),Vector3(13.94,.09,9.2),AMBER,LIGHT,1.7)
	for i in 8:
		var col := X*((i-3.5)*1.72)+Z*4.49
		g.tube(col+Y*.38,col+Y*4.26,.24,.19,IVORY,9)
		g.box(col+Y*.61,Vector3(.58,.39,.58),WHITE,G.MATTE,.31)
		g.box(col+Y*4.,Vector3(.56,.28,.48),IVORY,G.MATTE,.39)
		g.box(col+Y*((h+3.64)*.5),Vector3(.23,h-4.29,.36),IVORY,G.MATTE,.27)
		if i==7:
			continue
		for j in range(0,3+v%3):
			var center := col+Vector3(.86,2.35+2.96*j,-.21)
			g.box(center,Vector3(1.21,2.11,.08),SLATE)
			g.box(center,Vector3(.95,1.82,.12),IVORY,LIGHT,.44 if (i+j)%3 else .16)
			g.box(center+Z*.075,Vector3(.057,1.82,.035),SLATE)
			g.box(center+Z*.075,Vector3(1.0,.059,.035),SLATE)
	if v%2:
		g.box(Y*(h+1.05),Vector3(5.82,2.11,4.5),wall)
		g.tube(Y*(h+2.),Y*(h+4.54),3.56,.5,Color("468a84"),8,G.PAINT,true)
		g.tube(Y*(h+4.),Y*(h+6.46),.061,.051,AMBER,6)

static func _embankment(g: G) -> void:
	g.box(Y*.19,Vector3(.38,.46,5.31),STONE)
	g.box(Y*.48,Vector3(.48,.12,5.32),CYAN,LIGHT,1.31)
	for i in [-1,1]:
		g.box(Vector3(0.,.44,i*1.23),Vector3(.49,.98,.42),SLATE)
		g.box(Vector3(0.,.96,i*1.23),Vector3(.4,.16,.39),IVORY,LIGHT,1.34)
	g.box(Y*.81,Vector3(.14,.082,5.32),WHITE)

static func _viaduct(g: G) -> void:
	# The train uses a common translation in the vertex shader, so the
	# carriages keep their couplings throughout the crossing.
	for side: float in [-1.,1.]:
		var x := X*side*10.43
		g.box(x+Y*3.92,Vector3(1.39,9.2,1.71),STONE)
		for p: float in [-1.,1.]:
			g.tube(x+Y*5.,x+Y*8.6+X*(p*3.41),.63,.68,STONE,8)
	g.box(Y*8.81,Vector3(105.,1.48,4.2),STONE)
	g.box(Y*9.22+Z*2.13,Vector3(105.,.24,.13),RED)
	for j in range(-1,2):
		var pos := Vector3(12.28*j,11.25,0.)
		g.box(pos,Vector3(12.,2.97,2.9),WHITE,TRAIN)
		g.box(pos+Y*.23,Vector3(12.07,1.64,2.96),SLATE,TRAIN)
		g.box(pos-Y*.86,Vector3(12.09,.46,2.99),RED,TRAIN)
		g.box(pos+Y*1.54,Vector3(9.08,.28,2.43),Color("9b9e9e"),TRAIN)
		for k in 7:
			var pane := pos+Vector3((k-3)*1.64,.23,1.49)
			g.box(pane,Vector3(1.31,1.12,.045),Color("5f99b3"),TRAIN,.19)
			if k in [1,5]:
				g.box(pane-Y*.29,Vector3(.096,2.3,.11),WHITE,TRAIN)
		if j!=1:
			g.box(pos+X*6.12,Vector3(.38,2.21,2.32),SLATE,TRAIN)

static func _arch(g: G) -> void:
	for side: float in [-1.,1.]:
		var prev := Vector3(side*12.9,-3.,-26.)
		for i in range(1,25):
			var theta := PI*i/24.
			var next := Vector3(side*12.9,-3.+21.*sin(theta),-26.*cos(theta))
			g.tube(prev,next,.79,.82,RED,8,G.PAINT)
			g.tube(prev+X*side*1.21,next+X*side*1.21,.39,.41,RED,7)
			if i>2 and i<22:
				g.tube(next,Vector3(next.x,-3.,next.z),.09,.085,Color("ecbfa2"))
				if i%4==0:
					g.box(Vector3(0,next.y,next.z),Vector3(26.,.58,.94),RED)
			prev = next

static func _flats(g: G, v: int) -> void:
	var h := 21.+v*7.5
	var col: Color = [Color("bebaba"),Color("c09a82"),Color("d3bb96"),Color("95979c")][v]
	g.box(Y*(h*.5-2.),Vector3(12.6,h+4.,9.),col,WALL)
	for j in int(h/3.):
		g.box(Y*(j*3.+.51)+Z*.32,Vector3(12.83,.181,9.81),STONE)
	g.box(Y*h,Vector3(13.4,.47,9.74),SLATE)
	g.box(Y*(h+1.2),Vector3(5.4,2.33,6.22),col)
	for s: float in [-1.,1.]:
		g.box(Vector3(s*4.8,h*.5,4.59),Vector3(.53,h,.65),STONE)
		g.box(Vector3(s*3.16,3.95,5.36),Vector3(6.23,.22,2.29),BRICK)
		g.box(Vector3(s*3.16,3.75,6.45),Vector3(6.15,.29,.13),AMBER)

static func _pillar(g: G, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97*v+596
	var h := 22.+v*8.4
	var base := 3.9+.43*v
	var last := PackedVector3Array()
	for row in 12:
		var ring := PackedVector3Array()
		var height := -5.+(h+5.)*row/11.
		var rock := Color("8d8977").lerp(Color("524939"),rng.randf())
		for j in 15:
			var angle := j*TAU/15.
			var radius := base*(.8+.12*sin(j*12.14+v)+rng.randf_range(-.1,.1))
			if row<=2:
				radius += (3.-row)*1.37
			var p := Vector3(cos(angle)*radius,height,sin(angle)*radius)
			p.y += .59*sin(j*8.13+row*.36)
			ring.append(p)
		if row:
			for j in 15:
				var k := (j+1)%15
				var n := (ring[j]-last[j]).cross(last[k]-last[j]).normalized()
				g.face(last[j],ring[j],ring[k],last[k],rock,n,CLIFF)
		last = ring
	for i in 13:
		var theta := TAU*i/13.
		var crown := Vector3(cos(theta)*base*.57,h-.62,sin(theta)*base*.57)
		var green := Color("305432").lerp(Color("738042"),rng.randf())
		g.tube(crown-Y*1.07,crown+Y*rng.randf_range(.43,2.76),1.64,.52,green,7,G.MATTE,true)
	g.disk(Y*(h+.11),Y,base*.76,Color("465f35"),16)

static func _beacon(g: G) -> void:
	var clay := Color("d39556")
	for j in 8:
		var w := 7.41-.37*j
		g.box(Y*(j*1.25-.71),Vector3(w,1.41,w*.85),clay,CLIFF)
	g.box(Y*8.87,Vector3(5.01,.92,4.72),Color("b16b44"),CLIFF)
	for k in 4:
		for s: float in [-1.,1.]:
			g.box(Vector3((k-1.5)*1.34,9.71,s*2.04),Vector3(.78,1.32,.56),clay,CLIFF)
			g.box(Vector3(s*2.19,9.71,(k-1.5)*1.18),Vector3(.56,1.32,.73),clay,CLIFF)
	for s: float in [-1.,1.]:
		g.box(Vector3(0,6.8,s*2.24),Vector3(.72,1.41,.22),Color("5e392b"))
		g.box(Vector3(s*2.66,6.8,0),Vector3(.25,1.41,.72),Color("5e392b"))
		for j in 6:
			g.box(Vector3((j-2.5)*.84,8.28,s*2.47),Vector3(.22,.27,1.05),Color("72452c"))

static func _sand(t: float, u: float, v: int) -> float:
	var crest := .56+.16*sin(TAU*t+v)
	var f := u/crest if u<crest else (1.-u)/(1.-crest)
	var ridge := 1.-sqrt(.002+(1.-f)*(1.-f))
	return -4.2+pow(maxf(0.,sin(t*PI)),.84)*pow(maxf(0.,ridge),1.51)*(11.+v*4.2)

static func _dune(g: G, v: int) -> void:
	# Smooth normals over the low slopes; retain a narrow crest at the lee.
	const N := 32
	const D := .0025
	for i in N+1:
		var t := i/float(N)
		for k in N+1:
			var u := k/float(N)
			var p := Vector3((u-.5)*53.,_sand(t,u,v),(t-.5)*66.)
			var dx := (_sand(t,u+D,v)-_sand(t,u-D,v))/(106.*D)
			var dz := (_sand(t+D,u,v)-_sand(t-D,u,v))/(132.*D)
			var j := g.point(p,Vector3(-dx,1.,-dz).normalized(),Color("da995f"),SAND)
			if i and k:
				g.join(j-N-2,j-N-1,j,j-1)

static func _flag(g: G, v: int) -> void:
	var pole := Color("754835")
	g.tube(-Y*.2,Y*4.52,.086,.052,pole,7)
	g.tube(Y*4.36,Y*4.36+X*1.49,.061,.044,pole,6)
	var dye := Color("b82f19") if v%2 else Color("e8862b")
	for i in 7:
		var x := i*.21
		var a := Vector3(x,4.32,.11*sin(x*6.6))
		var b := Vector3(x+.21,4.32,.11*sin((x+.21)*6.6))
		g.face(a,b,b-Y*(1.87+.3*sin(x*2.)),a-Y*(1.87+.3*sin((x-.21)*2.)),dye,Z)
		g.face(a-Y*.2+Z*.02,b-Y*.2+Z*.02,b-Y*.29+Z*.02,a-Y*.29+Z*.02,AMBER,Z)

static func _lighthouse(g: G) -> void:
	for j in 7:
		var base := j*1.53-.46
		var radius := 1.87-j*.106
		g.tube(Y*base,Y*(base+1.53),radius,radius-.106,RED if j%2 else WHITE,18,G.MATTE,true)
	g.tube(Y*10.22,Y*10.61,2.13,2.13,SLATE,19,G.STEEL,true)
	g.tube(Y*10.63,Y*12.41,.94,.94,Color("ffe896"),16,LIGHT,true)
	for k in 14:
		var a := k*TAU/14.
		var p := Vector3(cos(a),0,sin(a))
		g.tube(p*1.98+Y*10.56,p*1.98+Y*11.47,.042,.042,SLATE,5)
		var nxt := (k+1)*TAU/14.
		var q := Vector3(cos(nxt),0,sin(nxt))
		g.tube(p*1.98+Y*11.47,q*1.98+Y*11.47,.06,.06,SLATE,5)
		if k%2:
			g.tube(p+Y*10.49,p+Y*12.47,.058,.058,SLATE,5)
	g.tube(Y*12.38,Y*13.76,1.46,.09,RED,18,G.PAINT,true)
	g.disk(Vector3(0,11.58,1.),Z,.48,IVORY,18,LIGHT,3.4)

static func _tile_house(g: G, v: int) -> void:
	var walls: Color = [IVORY,Color("f6af7c"),Color("ffeece"),Color("e7c89d")][v]
	var h := 6.58+(v%2)*2.82
	g.box(Vector3(0,h*.5-.9,-.92),Vector3(11.62,h+1.84,6.3),walls)
	g.box(Vector3(0,h-.43,2.91),Vector3(11.72,.86,2.23),walls)
	for j in 6:
		var x := (j-2.5)*1.93
		g.box(Vector3(x,h*.5,3.78),Vector3(.32,h,.44),WHITE)
		if j<5:
			g.box(Vector3(x+.96,1.6,2.25),Vector3(1.43,2.96,.09),Color("3d6d6a"))
			for k in 1+v%2:
				var center := Vector3(x+.96,4.76+k*2.84,2.27)
				g.box(center,Vector3(1.29,1.71,.14),Color("34717e"),LIGHT)
				g.box(center+Z*.08,Vector3(.09,1.71,.08),WHITE)
				g.box(center+Z*.08,Vector3(1.33,.084,.08),WHITE)
				g.box(center-Y*.47+Z*1.27,Vector3(1.85,.067,.08),SLATE)
				g.box(center-Y*.99+Z*.85,Vector3(2.,.14,1.74),WHITE)
				for a in 7:
					g.box(center+Vector3((a-3)*.25,-.75,1.27),Vector3(.042,.53,.05),SLATE)
	for side: float in [-1.,1.]:
		var ridge := Y*(h+2.12)
		var left := ridge-X*5.56
		var right := ridge+X*5.56
		var a := Vector3(-6.54,h,side*4.75)
		var b := Vector3(6.54,h,side*4.75)
		g.face(left,right,b,a,BRICK,Vector3(0,1,.47*side).normalized())
		g.tube(a,b,.158,.158,RED,7)
		for j in 21:
			g.tube(left.lerp(right,j/20.),a.lerp(b,j/20.),.081,.081,Color("e66a41"),5)
