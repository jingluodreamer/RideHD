extends Node3D
## The motorcycle store. The checker floor, counter and row of bikes follow
## the player's OLLEYS illustration. All three display bikes use live meshes.
const Geometry = preload("res://scenery/geometry.gd")
const Bike = preload("res://bike/bike.gd")
const Road = preload("res://course/road.gd")
const Hardware = preload("res://scenery/road_finish.gdshader")
const Tiles = preload("tiles.gdshader")
const DARK := Color("282b30")
const STEEL := Color("797e80")
const SEAL := Color("141519")
const CREAM := Color("beb29a")
const OCHRE := Color("de992c")
const RED := Color("9e2e24")
const DECK := .108
var g := Geometry.new()
var glass := Geometry.new()

func _ready() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(15.,19.)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = Tiles
	floor_mat.set_shader_parameter("concrete",Road.WALK)
	floor_mat.set_shader_parameter("grit",Road.ROUGH)
	floor_mat.set_shader_parameter("stones",Road.NORMAL)
	floor_mesh.material = floor_mat
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	add_child(floor_node)
	_hall()
	_counter()
	_display()
	_fixtures()
	for data in [g,glass]:
		var hardware := ShaderMaterial.new()
		hardware.shader = Hardware
		var mesh := ArrayMesh.new()
		data.append_to(mesh,hardware)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		if data==glass:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	g = null
	glass = null

func _hall() -> void:
	# Rows of clerestory windows, corrugated steel and roof trusses.
	g.box(Vector3(0,4.93,0),Vector3(15.,.16,19.),DARK)
	for side in [-1.,1.]:
		var z: float = side*8.91
		g.box(Vector3(0,2.4,z),Vector3(14.6,4.9,.18),Color("837c70"))
		g.box(Vector3(0,.64,z-side*.117),Vector3(14.6,1.3,.09),Color("38404a"))
		g.box(Vector3(0,1.31,z-side*.124),Vector3(14.6,.09,.10),RED)
		for i in 56:
			g.box(Vector3(-7.+i*.25,3.13,z-side*.106),Vector3(.018,3.45,.046),Color("706e63"))
		var x: float = side*6.96
		g.box(Vector3(x,.83,0.),Vector3(.22,1.66,18.),Color("43454a"))
		g.box(Vector3(x,1.69,0.),Vector3(.29,.079,18.),RED)
		g.box(Vector3(x,2.26,0.),Vector3(.20,1.05,18.),Color("9c8f79"))
		g.box(Vector3(x,4.56,0.),Vector3(.22,.57,18.),DARK)
		for j in 12:
			var depth := -8.25+j*1.5
			var tint := Color("ecdac1") if j%4 else Color("b9c6ce")
			glass.box(Vector3(x,3.53,depth),Vector3(.038,1.52,1.5),tint,Geometry.GLASS,1.72 if side<0 else .32)
			g.box(Vector3(x,3.52,depth-.74),Vector3(.21,1.58,.056),DARK)
			g.box(Vector3(x,3.52,depth),Vector3(.12,1.58,.033),DARK)
		g.box(Vector3(x,3.53,0.),Vector3(.2,.064,18.),DARK)
		for j in 5:
			var depth := -8.8+j*4.4
			g.box(Vector3(x-side*.16,2.42,depth),Vector3(.17,4.84,.26),DARK,Geometry.STEEL)
			g.box(Vector3(x-side*.26,2.42,depth),Vector3(.07,4.84,.34),STEEL,Geometry.STEEL)
			g.box(Vector3(x-side*.24,.12,depth),Vector3(.39,.24,.55),DARK)
			g.tube(Vector3(x-side*.2,3.84,depth),Vector3(x-side*1.4,4.8,depth),.08,.08,DARK,6)
		for i in 3:
			var h := 2.5+i*.098
			g.tube(Vector3(x-side*.36,h,-8.8),Vector3(x-side*.36,h,8.8),.029,.029,STEEL,10,Geometry.STEEL)
	for z in [-6.,-3.,0.,3.,6.]:
		g.box(Vector3(0,4.72,z),Vector3(14.,.24,.17),Color("383838"),Geometry.STEEL)
	g.box(Vector3(5.78,1.19,-1.), Vector3(.6,2.38,8.),DARK)
	# The roller door sits behind the back row of bikes.
	g.box(Vector3(-2.43,1.92,-8.72),Vector3(5.5,3.84,.13),DARK)
	for i in 28:
		var h := .078+i*.131
		g.box(Vector3(-2.43,h,-8.59),Vector3(5.27,.126,.12),Color("585e63"),Geometry.STEEL)
		g.box(Vector3(-2.43,h-.05,-8.525),Vector3(5.27,.017,.02),STEEL,Geometry.STEEL)

func _counter() -> void:
	# Dark timber counter, cash register and stocked metal shelving.
	g.box(Vector3(-5.32,.51,3.65),Vector3(.84,1.02,3.74),Color("70462f"))
	for i in 22:
		g.box(Vector3(-4.89,.49,1.87+i*.17),Vector3(.036,.93,.155),Color("82553b"))
	g.box(Vector3(-5.28,1.056,3.65),Vector3(1.03,.089,3.92),Color("2d2828"))
	g.box(Vector3(-5.25,1.18,4.48),Vector3(.47,.19,.46),SEAL)
	g.box(Vector3(-5.18,1.31,4.48),Vector3(.32,.109,.43),Color("b4ad91"))
	for i in 7:
		g.box(Vector3(-5.,1.34,4.32+.049*i),Vector3(.06,.028,.038),CREAM)
	for start in [-4.92,2.02]:
		g.box(Vector3(-6.61,1.13,start+1.18),Vector3(.26,2.26,2.62),DARK)
		for i in 3:
			var y := .86+i*.45
			g.box(Vector3(-6.35,y,start+1.19),Vector3(.55,.038,2.54),STEEL,Geometry.STEEL)
			for j in 14:
				var z: float = start+j*.177
				var height := .22 + .035*((j*7+i)%4)
				var tint: Color = [RED,Color("476071"),DARK,OCHRE,CREAM][posmod(j/3+2*i,5)]
				g.tube(Vector3(-6.2,y+.02,z),Vector3(-6.2,y+height,z),.065,.065,tint,10,Geometry.PAINT,true)
				g.tube(Vector3(-6.2,y+height,z),Vector3(-6.2,y+height+.038,z),.03,.03,SEAL,9,Geometry.RUBBER,true)
				g.tube(Vector3(-6.2,y+.077,z),Vector3(-6.2,y+.134,z),.067,.067,CREAM,10)
	g.box(Vector3(-6.48,2.45,3.22),Vector3(.23,.68,3.),SEAL)
	g.box(Vector3(-6.35,2.45,3.22),Vector3(.04,.58,2.88),OCHRE,Geometry.PAINT,.28)
	var title := Label3D.new()
	title.text = "PARTS"
	title.modulate = Color("1a1c21")
	title.font_size = 96
	title.pixel_size = .005
	title.outline_size = 0
	title.rotation.y = PI*.5
	title.position = Vector3(-6.31,2.45,3.22)
	add_child(title)
	for j in 2:
		var z := -1.39+j*1.25
		g.box(Vector3(-5.86,.57,z),Vector3(.74,1.01,1.19),RED,Geometry.PAINT)
		g.box(Vector3(-5.86,1.11,z),Vector3(.78,.084,1.24),DARK)
		for i in 6:
			var y := .22+.15*i
			g.box(Vector3(-5.49,y,z),Vector3(.04,.136,1.11),Color("b4392c"),Geometry.PAINT)
			g.box(Vector3(-5.45,y+.037,z),Vector3(.054,.027,.94),STEEL,Geometry.STEEL)

func _display() -> void:
	# A fixed chock supports the front tyre on the steel plinth.
	g.tube(Vector3.ZERO,Vector3.UP*.068,1.51,1.51,SEAL,96,Geometry.STEEL,true)
	g.tube(Vector3.UP*.068,Vector3.UP*.081,1.515,1.515,OCHRE,96,Geometry.PAINT,true)
	g.tube(Vector3.UP*.081,Vector3.UP*DECK,1.51,1.49,Color("4a4b4b"),96,Geometry.STEEL,true)
	for j in 36:
		var a := TAU*j/36.
		g.disk(Vector3(cos(a)*1.42,DECK+.002,sin(a)*1.42),Vector3.UP,.011,STEEL,8,Geometry.CHROME)
	for s in [-1.,1.]:
		g.box(Vector3(s*.113,DECK+.018,-.85),Vector3(.045,.036,.51),DARK,Geometry.STEEL)
		g.tube(Vector3(s*.113,DECK+.025,-1.08),Vector3(s*.113,DECK+.196,-1.01),.016,.016,STEEL,8,Geometry.CHROME)
	g.tube(Vector3(-.113,DECK+.196,-1.01),Vector3(.113,DECK+.196,-1.01),.016,.016,SEAL,10,Geometry.RUBBER,true)
	for i in 3:
		var other := Bike.new()
		add_child(other)
		other.position = Vector3(-3.36,0.,-4.84+i*1.89)
		other.rotation.y = -.99
		other.setup(10+i,Color(["9d2219","be7624","22303d"][i]),false,false)
		other.pose(0.,{"variant":[7,4,12][i]})
		g.box(Vector3(-3.36,.015,-4.84+i*1.89),Vector3(2.54,.03,1.72),Color("1c1b1c"),Geometry.RUBBER)

func _fixtures() -> void:
	for z in [-4.5,-1.5,1.5,4.5]:
		for x in [-5.,-1.72,1.72,5.]:
			g.tube(Vector3(x,3.63,z),Vector3(x,4.83,z),.017,.017,SEAL,7)
			g.tube(Vector3(x,3.41,z),Vector3(x,3.68,z),.386,.114,Color("47474a"),22,Geometry.STEEL)
			g.disk(Vector3(x,3.405,z),Vector3.DOWN,.385,Color("ffdfac"),24,Geometry.MATTE,3.8)
	for p in [Vector3(-4.6,3.33,2.74),Vector3(-3.24,3.36,-3.13),Vector3(1.32,3.41,-1.48)]:
		var lamp := SpotLight3D.new()
		lamp.position = p
		lamp.light_color = Color("ffdab0")
		lamp.light_energy = 12. if p.x<0 else 6.
		lamp.spot_angle = 47.
		lamp.spot_range = 6.8
		lamp.light_specular = .35
		lamp.rotation.x = -PI/2.
		add_child(lamp)
