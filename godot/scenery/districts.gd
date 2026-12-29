extends RefCounted
## Road-local metres. The harbour occupies the left bank. The resorts
## are set back from the right curb, facing approaching traffic.
const G := preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LIGHT := G.GLASS
const HULL := Color("253e59")
const STEEL := Color("65829e")
const RUST := Color("de442a")
const IVORY := Color("fff4d4")
const GOLD := Color("ffbc39")
const BLUE := Color("2fcaef")
const CRATES := [Color("bc4226"),Color("375990"),Color("33828b"),Color("e39d30")]

static func crane(g: G) -> void:
	# A container crane on its own inset quay. The seaward end of
	# the cantilever extends past both sets of trussed supports.
	g.box(-Y*1.12,Vector3(11.45,2.34,15.),HULL)
	g.box(Y*.13,Vector3(11.68,.36,15.3),STEEL)
	for z: float in [-4.6,4.6]:
		for direction: float in [-1.,1.]:
			var foot := Vector3(direction*4.05,.12,z)
			var top := Vector3(direction*2.35,17.7,z*.67)
			g.tube(foot,top,.53,.46,RUST,8)
			g.tube(foot.lerp(top,.17),Vector3(-top.x,12.,top.z),.14,.14,IVORY,6)
			g.box(foot+Y*.67,Vector3(1.44,1.31,1.72),STEEL)
		g.box(Vector3(-9.,17.5,z*.67),Vector3(32.,1.03,.92),RUST)
		g.box(Vector3(-9.,18.45,z*.67),Vector3(32.,.24,.29),IVORY,LIGHT,.78)
		var cap := Vector3(-1.,26.4,z*.58)
		g.tube(Vector3(-2.4,17.2,z*.67),cap,.29,.32,IVORY)
		g.tube(Vector3(2.4,17.2,z*.67),cap,.31,.32,RUST)
		for k in [-24.,-17.,-11.,6.6]:
			g.tube(cap,Vector3(k,17.8,z*.67),.067,.067,IVORY,6)
		for k in 9:
			g.box(Vector3(-24.+k*3.8,16.93,z*.67),Vector3(.37,.31,.45),GOLD,LIGHT,3.6)
		g.box(cap,Vector3(.44,.47,.44),RUST,LIGHT,3.8)
	g.box(Vector3(-4.,16.04,3.16),Vector3(2.75,1.98,1.39),RUST)
	g.box(Vector3(-4.,16.37,3.86),Vector3(2.42,1.08,.07),BLUE,LIGHT,1.9)
	for x: float in [-14.,-10.]:
		for z: float in [-1.6,1.6]:
			g.tube(Vector3(x,10.38,z),Vector3(x,17.7,z),.041,.041,IVORY,5)
	g.box(Vector3(-12.,9.69,0.),Vector3(5.7,1.78,3.55),RUST)
	g.box(Vector3(-12.,10.71,0.),Vector3(5.83,.46,3.78),GOLD,LIGHT,.66)

static func freighter(g: G, v: int) -> void:
	g.box(-Y*.43,Vector3(8.8,3.05,32.),HULL)
	for i in 5:
		g.box(Vector3(0,-.43,-16.87-i*1.69),Vector3(8.68-i*1.75,3.,1.72),HULL)
		g.box(Vector3(0,1.12,-16.87-i*1.69),Vector3(8.84-i*1.75,.16,1.72),IVORY)
	g.box(Y*1.16,Vector3(8.96,.27,32.18),IVORY)
	for i in 4:
		for j in 3:
			for k in 1+(i+j+v)%3:
				var p := Vector3((j-1)*2.68,2.32+k*2.14,-13.+i*6.26)
				g.box(p,Vector3(2.57,2.05,6.18),CRATES[(i*3+j+k+v)%4])
				g.box(p+Z*3.09,Vector3(.055,2.01,.035),STEEL)
	for k in 3:
		g.box(Vector3(0,2.+k*1.86,12.3),Vector3(7.9-k*.54,1.87,5.62),IVORY)
		g.box(Vector3(0,2.37+k*1.86,12.3),Vector3(8.-k*.54,.61,5.67),GOLD,LIGHT,1.15)
	g.tube(Z*12.+Y*6.,Z*12.+Y*11.,.13,.11,IVORY)
	g.box(Z*12.+Y*11.,Vector3(.5,.39,.4),RUST,LIGHT,3.74)

static func pyramid(g: G) -> void:
	g.box(Y*.02,Vector3(34.6,3.1,34.6),Color("6b393a"))
	g.box(Y*1.64,Vector3(34.86,.42,34.86),GOLD,LIGHT,2.51)
	for axis: Vector3 in [X,Z,-X,-Z]:
		var across := Y.cross(axis)
		var a := (axis-across)*16.9+Y*1.72
		var b := (axis+across)*16.9+Y*1.72
		var tip := Y*30.2
		g.face(a,a.lerp(tip,.985),b.lerp(tip,.985),b,Color("693453"),(axis+Y*.59).normalized(),Vector2(.23,-21.))
		g.tube(a,tip,.29,.14,GOLD,6,LIGHT,false,3.1)
		for i in range(1,12):
			var t := i/12.
			var u := a.lerp(tip,t)
			var w := b.lerp(tip,t)
			g.tube(u,w,.088,.088,GOLD if i%3 else IVORY,5,LIGHT,false,1.52)
	g.tube(Y*30.,Y*32.2,.46,.15,IVORY,8,LIGHT,true,4.)
	for side: float in [-1.,1.]:
		g.box(Vector3(side*4.7,2.,17.9),Vector3(.85,5.42,2.65),IVORY)
	g.box(Vector3(0,4.21,18.),Vector3(10.52,2.17,2.24),Color("3d1427"))
	g.box(Vector3(0,5.42,18.),Vector3(10.73,.22,2.33),GOLD,LIGHT,2.42)

static func pavilion(g: G) -> void:
	g.tube(-Y*1.6,Y*4.2,12.2,10.74,HULL,32)
	for i in 3:
		g.tube(Y*(.4+i),Y*(.59+i),12.13-i*.25,12.13-i*.25,BLUE,32,LIGHT,false,1.98)
	for i in 22:
		var a := PI*i/22.
		var b := PI*(i+1)/22.
		g.tube(Y*(15.-cos(a)*14.),Y*(15.-cos(b)*14.),maxf(.025,14.*sin(a)),maxf(.025,14.*sin(b)),IVORY,38,Vector2(.26,-20.))
