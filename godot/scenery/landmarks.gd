extends RefCounted
## Local Y is up, front faces +Z. A single cache is shared by the track
## selector and the race so passing another sign never rebuilds its mesh.
const Tour := preload("res://tour.gd")
const Road := preload("res://course/road.gd")
const Challenge := preload("challenge.gd")
const Districts := preload("districts.gd")
const China := preload("china.gd")
const Geometry = preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STEEL := Color("667083")
const NIGHT := Color("182039")
const WHITE := Color("f6f4df")
const SCARLET := Color("ff4636")
const GOLD := Color("ffb635")
const CYAN := Color("26efff")
const PINK := Color("ff2780")
const BLUE := Color("1754b7")
const LIME := Color("92ffd7")
const INSET := Vector2(.45,-6.)
const SAIL := Vector2(.57,-7.)
const WHEEL := Vector2(.45,-11.)
const LIT := Geometry.GLASS
const TOKYO := ["東京","湾岸","高速","夜行"]
const VEGAS := ["VEGAS","NOVA","LUCKY","OASIS"]
var _meshes: Dictionary[String,ArrayMesh] = {}
var _material := ShaderMaterial.new()
var _font := SystemFont.new()

func _init() -> void:
	_material.shader = preload("landmarks.gdshader")
	_material.set_shader_parameter("stone",preload("res://scenery/cliff_side_diff_2k.jpg"))
	_font.font_names = PackedStringArray(["Helvetica Neue","Arial","PingFang SC","Microsoft YaHei"])
	_font.font_weight = 900
	_font.fallbacks = [preload("res://fonts/RideSans.ttf")]

func tick(seconds: float) -> void:
	_material.set_shader_parameter("seconds",seconds)

func _label(node: Node3D, text: String, at: Vector3, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.position = at
	label.text = text
	label.font = _font
	label.font_size = 96
	label.pixel_size = height/96.
	label.modulate = color
	label.outline_size = 3
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = 149.
	label.visibility_range_end_margin = 12.
	node.add_child(label)

func make(kind: String, variant: int) -> MeshInstance3D:
	var v := posmod(variant,4)
	var key := kind+str(v)
	if not _meshes.has(key):
		var g := Geometry.new()
		match kind:
			"office","hotel": _highrise(g,v,kind=="hotel")
			"board","casino": _billboard(g,v,kind=="casino")
			"mast": _mast(g)
			"bridge": _bridge(g)
			"parapet":
				g.box(Y*.31,Vector3(.54,1.15,4.),STEEL)
				g.box(Y*.94,Vector3(.54,.09,4.),CYAN,LIT,2.)
			"express": _express(g)
			"wheel": _wheel(g)
			"crane": Districts.crane(g)
			"freighter": Districts.freighter(g,v)
			"pyramid": Districts.pyramid(g)
			"pavilion": Districts.pavilion(g)
			"pass": _pass(g)
			"gate": _gate(g)
			"mesa": _mesa(g,v)
			"mill": _mill(g)
			"villa": _villa(g,v)
			"light": _light(g,v)
			"river_sign": _billboard(g,v,false)
			"clock","terrace","tower_bridge","bus","spire","halo","glass","sail","torii","pagoda","lantern","basalt","caldera","post","bairro","granite","tramway":
				Challenge.build(g,kind,v)
			_: China.build(g,kind,v)
		var mesh := ArrayMesh.new()
		g.append_to(mesh,_material)
		_meshes[key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = _meshes[key]
	node.name = key
	match kind:
		"board":
			_label(node,TOKYO[v].substr(0,1)+"\n"+TOKYO[v].substr(1),Vector3(0,7.26,.31),1.61,WHITE)
		"river_sign":
			var face: String = ["浦江","上海","外滩","滨江"][v]
			_label(node,face.substr(0,1)+"\n"+face.substr(1),Vector3(0,7.26,.31),1.61,WHITE)
		"viaduct": node.extra_cull_margin = 39.
		"bus": _label(node,"ROUTE  12",Vector3(0,2.54,5.32),.315,GOLD)
		"casino": _label(node,VEGAS[v],Vector3(0,7.12,.31),1.08,WHITE)
		"express":
			_label(node,"湾岸線    BAY ROUTE",Vector3(-3.84,7.53,.26),.65,WHITE)
			_label(node,"左側通行   KEEP LEFT",Vector3(-3.84,6.79,.26),.48,WHITE)
		"bridge": _label(node,"BAY    •    07",Vector3(0,7.35,.46),.89,WHITE)
		"pass": _label(node,"COL   2140 m",Vector3(0,2.61,.115),.39,WHITE)
		"pyramid": _label(node,"S O L",Vector3(0.,4.2,19.17),1.58,GOLD)
		"light","wheel","mast","crane","freighter","pavilion": node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _highrise(g: Geometry, v: int, resort: bool) -> void:
	var w := 12.6 if resort else 11.8
	var h := float([17.,26.,35.,49.][v])
	var edge: Color = [PINK,GOLD,Color("ff6957"),Color("b576ff")][v] if resort else [CYAN,PINK,BLUE,LIME][v]
	var tint := Color("875c67" if resort else "344469")
	g.box(Y*(h*.5-1.3),Vector3(w,h+2.6,10.8),tint,Vector2(.61,-5. if resort else -4.))
	g.box(Y*(h+.06),Vector3(w+.22,.2,11.03),edge,LIT,2.3)
	g.box(Y*(h+1.),Vector3(w*.65,1.84,7.2),tint)
	g.box(Y*1.64,Vector3(w+.43,4.71,11.75),NIGHT,Geometry.PAINT)
	g.box(Y*4.,Vector3(w+.66,.2,12.4),edge,LIT,2.4)
	for side: float in [-1.,1.]:
		for a: float in [-1.,1.]:
			g.box(Vector3(side*w*.5,h*.5,a*5.39),Vector3(.22,h,.23),edge,LIT,1.7)
		for j in 8:
			var xx := (j-3.5)*1.53
			var glow := .085 if (j+v)%3==0 else (.23 if j%2==1 else .39)
			g.box(Vector3(xx,1.91,side*5.89),Vector3(1.34,3.24,.04),Color("ebc28b" if resort else "9ed8ff"),LIT,glow)
			g.box(Vector3(xx,3.13,side*6.02),Vector3(1.51,.13,.67),STEEL)
			g.box(Vector3(xx-.71,1.77,side*6.11),Vector3(.23,3.34,.47),tint)
			g.box(Vector3(xx,1.2,side*5.93),Vector3(1.36,.065,.06),STEEL)
		if resort:
			for j in int((h-4.)/5.86):
				g.box(Y*(5.86+j*5.86)+Z*(5.45*side),Vector3(w,.16,.15),GOLD,LIT,1.3)
		else:
			g.tube(Vector3(2.*side,h,0),Vector3(2.*side,h+4.,0),.06,.05,STEEL)
			g.disk(Vector3(2.*side,h+4.,.07),Z,.135,SCARLET,8,LIT,4.)

func _light(g: Geometry, v: int) -> void:
	var col: Color = [CYAN,PINK,GOLD,Color("ff798a")][v]
	g.tube(-Y*.23,Y*7.6,.134,.07,STEEL,9,Geometry.STEEL)
	g.box(Y*4.74+Z*.094,Vector3(.12,4.25,.085),col,LIT,2.98)
	g.tube(Y*7.4,Y*7.92+Z*2.6,.097,.083,STEEL)
	g.box(Y*7.89+Z*2.41,Vector3(.36,.12,.99),WHITE,LIT,3.)

func _billboard(g: Geometry, v: int, resort: bool) -> void:
	var edge: Color = [GOLD,PINK,CYAN,GOLD][v] if resort else [CYAN,PINK,LIME,SCARLET][v]
	var panel := Vector3(5.32,2.33,.45) if resort else Vector3(2.21,5.83,.39)
	var mid := Y*(7.12 if resort else 7.26)
	var w := panel.x*.5
	var h := panel.y*.5
	g.box(Y*2.43,Vector3(.24,5.39,.32),STEEL,Geometry.STEEL)
	g.box(mid,panel,NIGHT)
	g.box(mid+Z*.03,panel*Vector3(.93,.91,.98),edge,LIT,.08)
	for s: float in [-1.,1.]:
		g.box(mid+X*(s*w),Vector3(.117,panel.y,.53),edge,LIT,3.8)
		g.box(mid+Y*(s*h),Vector3(panel.x,.102,.53),edge,LIT,3.8)
		if resort:
			for i in 15:
				g.disk(mid+Vector3((i-7)*.36,s*(h+.295),.27),Z,.085,WHITE,8,LIT,3.5)
			g.tube(mid+X*(s*w)+Y*1.14,mid+Y*2.31,.065,.065,edge)
	if resort:
		for i in 8:
			var dir := Vector3(cos(i*PI/4.),sin(i*PI/4.),0)
			g.tube(mid+2.38*Y,mid+2.38*Y+dir*(.59 if i%2 else 1.15),.097,.025,GOLD)
		g.disk(mid+2.38*Y+Z*.1,Z,.36,GOLD,12,LIT,3.7)

func _mast(g: Geometry) -> void:
	# A tapering, illuminated lattice with two observation platforms.
	var levels := [Vector2(-2.,8.),Vector2(11.,4.8),Vector2(21.,2.7),Vector2(30.,1.92),Vector2(43.,.92),Vector2(52.,.44)]
	for i in range(1,levels.size()):
		var lo: Vector2 = levels[i-1]
		var hi: Vector2 = levels[i]
		for sx: float in [-1.,1.]:
			for sz: float in [-1.,1.]:
				var a := Vector3(sx*lo.y,lo.x,sz*lo.y)
				var b := Vector3(sx*hi.y,hi.x,sz*hi.y)
				g.tube(a,b,.45,.32,SCARLET)
				g.tube(a,Vector3(-b.x,b.y,b.z),.19,.15,GOLD)
				g.tube(a,Vector3(b.x,b.y,-b.z),.19,.15,SCARLET)
				g.box(b,Vector3(.82,.87,.82),WHITE,LIT,2.)
				for j in 6:
					g.box(a.lerp(b,j/6.),Vector3(.82,.92,.82),SCARLET,LIT,3.)
		if i in [2,4]:
			var w := hi.y*3.74
			g.box(Y*hi.x,Vector3(w,1.67,w),GOLD,LIT,1.48)
			g.box(Y*(hi.x+1.),Vector3(w+.4,.32,w+.4),WHITE,LIT,2.21)
	for j in 8:
		g.box(Y*(52.+j*1.45),Vector3(.48,1.46,.48),SCARLET if j%2 else WHITE,LIT,2.9)

func _express(g: Geometry) -> void:
	# A cantilever over the two left lanes. The post sits off the kerb.
	var center := Vector3(-3.84,6.94,0.)
	g.tube(Vector3(-9.45,-.62,0.),Vector3(-9.45,8.28,0.),.21,.19,STEEL,10)
	g.tube(Vector3(-9.45,4.29,0.),Vector3(-6.55,7.6,0.),.12,.12,STEEL)
	for h: float in [6.35,7.73]:
		g.box(Vector3(-4.83,h,-.28),Vector3(9.41,.18,.31),STEEL)
	g.box(center,Vector3(8.24,2.48,.4),Color("047c54"),Geometry.MATTE,.74)
	for s: float in [-1.,1.]:
		g.box(center+Vector3(s*4.01,0.,.21),Vector3(.061,2.32,.04),WHITE,LIT,1.92)
		g.box(center+Vector3(0.,s*1.14,.21),Vector3(8.06,.062,.04),WHITE,LIT,1.92)
	for x: float in [-5.77,-1.92]:
		var top := Vector3(x,6.52,.22)
		g.box(top-Y*.19,Vector3(.14,.43,.04),WHITE,LIT,2.42)
		for s: float in [-1.,1.]:
			g.tube(top-Y*.53,top+X*.35*s-Y*.21,.079,.079,WHITE,6,LIT,false,2.42)

func _bridge(g: Geometry) -> void:
	for s: float in [-1.,1.]:
		var foot := X*s*(Tour.BRIDGE_FACE+.52)
		g.box(foot+Y*12.,Vector3(1.04,25.,1.17),Color("809bbd"),Geometry.STEEL)
		g.box(foot+Y*12.+Z*.61,Vector3(.19,24.,.08),CYAN,LIT,3.6)
		g.box(foot+Y*24.69,Vector3(.65,.59,.63),SCARLET,LIT,3.4)
	g.box(Y*22.,Vector3(19.,1.13,.86),WHITE)
	g.box(Y*7.35,Vector3(19.,1.6,.82),Color("136066"),Geometry.PAINT,.68)
	g.box(Y*8.12+Z*.42,Vector3(19.,.086,.084),CYAN,LIT,2.81)

# Stay anchorages follow the actual parapets on both sides of each
# pylon. The pylon mesh is shared, only its 24 cables vary along a span.
func stays(node: MeshInstance3D, road: Road, i: int) -> void:
	var g := Geometry.new()
	var local := node.transform.affine_inverse()
	for direction in [-1,1]:
		for k in range(1,7):
			var j: int = i+direction*k
			if j<0 or j>=road.tiles.size():
				break
			var side := Vector3(cos(road.angle[j]),0.,sin(road.angle[j]))
			for sign_x: float in [-1.,1.]:
				var start := X*sign_x*(Tour.BRIDGE_FACE+.52)+Y*(24.-k*1.34)
				var end := road.center[j]+side*sign_x*Tour.BRIDGE_CENTER+Y*.94
				g.tube(start,local*end,.086,.057,WHITE,6)
	var cables := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	g.append_to(mesh,_material)
	cables.mesh = mesh
	cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(cables)

func _wheel(g: Geometry) -> void:
	var hub := Y*22.
	for s: float in [-1.,1.]:
		g.tube(Vector3(s*6.,-2.,1.),hub,.64,.34,WHITE)
		g.tube(Vector3(s*6.,-2.,-2.),hub,.64,.34,WHITE)
	for i in 56:
		var a := TAU*i/56.
		var b := TAU*(i+1)/56.
		var u := Vector3(cos(a),sin(a),0.)
		var v := Vector3(cos(b),sin(b),0.)
		for r: float in [17.6,18.9]:
			g.tube(hub+u*r,hub+v*r,.19,.19,WHITE,6,WHEEL)
		g.tube(hub,hub+u*18.9,.039,.039,GOLD,5,WHEEL)
		g.tube(hub+u*17.6,hub+v*18.9,.12,.12,PINK,6,WHEEL)
		g.box(hub+u*18.9,Vector3(.78,.78,.89),GOLD,WHEEL,3.75)
		if i%2==0:
			# Cabin phase is constant across its vertices. Unlike the rim,
			# the floor stays level as the suspension point moves.
			var cabin := Vector2(.37,-12.-a)
			g.tube(hub+u*18.9,hub+u*19.97,.083,.083,WHITE,6,WHEEL)
			g.box(hub+u*19.97,Vector3(1.84,1.46,1.9),PINK if i%4 else CYAN,cabin,2.4)
			g.box(hub+u*19.97+Z*.95,Vector3(1.47,.71,.06),NIGHT,cabin,.6)
	g.disk(hub+Z*.39,Z,1.87,WHITE,22,LIT,3.2)

func _pass(g: Geometry) -> void:
	for s: float in [-1.,1.]:
		g.box(Vector3(s*1.3,1.28,0),Vector3(.123,3.4,.115),STEEL)
	g.box(Y*2.61,Vector3(3.52,1.05,.18),BLUE)
	for s: float in [-1.,1.]:
		g.box(Vector3(0,2.61+s*.476,.09),Vector3(3.41,.058,.028),WHITE)
	g.box(Y*3.17,Vector3(3.64,.14,.39),WHITE)

func _gate(g: Geometry) -> void:
	var clay := Color("bf6240")
	var sand := Color("f4b76e")
	for s: float in [-1.,1.]:
		var foot := 6.72*s*X
		g.box(foot+Y*4.21,Vector3(2.48,10.11,2.94),clay,INSET)
		g.box(foot+Y*9.13,Vector3(2.92,.39,3.32),sand)
		g.box(foot+Y*5.5,Vector3(2.59,.38,3.09),sand)
		for h: float in [1.36,3.2,7.]:
			g.box(foot+Y*h+Z*1.477,Vector3(.37,.86,.05),Color("42262b"))
		for k in 4:
			g.box(foot+Y*9.56+X*(k-1.5)*.69,Vector3(.44,.82,2.89),clay,INSET)
	for k in 22:
		var angle := PI*k/22.
		var next := PI*(k+1)/22.
		var a := Vector3(5.5*cos(angle),4.18+3.3*sin(angle),1.31)
		var b := Vector3(5.5*cos(next),4.18+3.3*sin(next),1.31)
		var cap_a := Vector3(a.x,8.57,a.z)
		var cap_b := Vector3(b.x,8.57,b.z)
		var cut := Vector3(0,.46,0)
		g.face(a,b,b+cut,a+cut,sand if k%2==0 else clay,Z)
		g.face(a+cut,b+cut,cap_b,cap_a,clay,Z,INSET)
		g.face(a,b,b-Z*2.62,a-Z*2.62,clay,Vector3.DOWN,INSET)
		g.face(a-Z*2.62,b-Z*2.62,cap_b-Z*2.62,cap_a-Z*2.62,clay,-Z)
	g.box(Y*8.49,Vector3(11.24,.35,2.74),sand)
	for j in 32:
		g.box(Vector3((j-15.5)*.34,8.49,1.39),Vector3(.16,.22,.06),Color("13747d"))

func _mesa(g: Geometry, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5911+v
	var levels := [Vector2(-6.,10.),Vector2(2.,8.),Vector2(6.,5.66),Vector2(6.3,4.2),
		Vector2(10.,3.72),Vector2(13.8,3.51),Vector2(14.3,3.68),Vector2(15.,3.1)]
	var lower := PackedVector3Array()
	for i in levels.size():
		var ring := PackedVector3Array()
		var col := Color("b55032").lerp(Color("ea9550"),rng.randf())
		for j in 12:
			var a := j*TAU/12.
			var radius: float = levels[i].y*(.96+.13*sin(j*8.321+v)+rng.randf_range(-.11,.14))
			var height: float = levels[i].x*(.79+v*.14)+sin(9.19*j)*.38
			ring.append(Vector3(cos(a)*radius,height,sin(a)*radius))
		if i:
			for j in 12:
				var k := (j+1)%12
				var n := (ring[j]-lower[j]).cross(lower[k]-lower[j]).normalized()
				g.face(lower[j],ring[j],ring[k],lower[k],col,n,INSET)
		lower = ring
	g.disk(Vector3(0.,15.*(.79+v*.14),0.),Y,3.35,Color("e4a768"),12,INSET)

func _mill(g: Geometry) -> void:
	g.tube(-Y*.86,Y*6.73,2.29,1.61,WHITE,24,Geometry.MATTE,true)
	g.tube(Y*6.67,Y*8.7,1.96,.08,Color("ba633b"),20)
	g.box(Vector3(0,1.02,2.17),Vector3(1.,2.35,.14),BLUE)
	g.box(Vector3(0,4.14,1.9),Vector3(.73,.94,.12),BLUE)
	var hub := Vector3(0,6.2,2.48)
	g.tube(hub-Z*1.17,hub+Z*.17,.18,.18,Color("865533"),10,Geometry.MATTE,true)
	for j in 10:
		var a := j*TAU/10.
		var ray := Vector3(cos(a),sin(a),0.)
		var tangent := Vector3(-sin(a),cos(a),0.)
		g.tube(hub,hub+ray*4.02,.06,.035,Color("694530"),6,SAIL)
		var top := hub+ray*3.94
		var root := hub+ray*.93
		g.face(root,top,top+tangent*.91+Z*.14,root+tangent*.053,WHITE,Z,SAIL)
		g.tube(top,top+tangent*.91+Z*.14,.024,.024,BLUE,5,SAIL)

func _villa(g: Geometry, v: int) -> void:
	g.box(Y*1.31,Vector3(9.7,5.06,6.21),WHITE)
	g.box(Y*3.78,Vector3(10.,.28,6.54),Color("f7fbff"))
	g.box(Vector3(-1.9,4.77,-.51),Vector3(4.69,3.09,4.82),WHITE)
	g.box(Vector3(-1.9,6.31,-.51),Vector3(4.96,.22,5.),BLUE)
	for j in 5:
		var p := Vector3((j-2)*1.91,1.85,3.12)
		var h := 2. if j!=2 else 3.62
		g.box(p,Vector3(1.04,h,.11),BLUE)
		g.box(p+Y*(.5*h),Vector3(1.27,.128,.31),WHITE)
		if j!=2:
			g.box(p+Z*.066,Vector3(.05,h,.045),WHITE)
			g.box(p+Z*.066,Vector3(1.05,.05,.045),WHITE)
	if v%2==0:
		var center := Vector3(2.09,3.74,-.7)
		g.tube(center,center+Y*2.63,1.79,1.79,WHITE,20)
		for i in 7:
			var a := PI*i/14.
			var b := PI*(i+1)/14.
			g.tube(center+Y*(2.6+sin(a)*1.94),center+Y*(2.6+sin(b)*1.94),
				1.94*cos(a),maxf(.01,1.94*cos(b)),BLUE,20,Geometry.PAINT)
