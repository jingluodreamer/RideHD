extends Node3D

const Road = preload("res://course/road.gd")
const Geometry = preload("geometry.gd")
const Lining = preload("lining.gdshader")
const Stone = preload("cliff.gdshader")
const Finish = preload("road_finish.gdshader")
const ARC := 18
const SPRING := 3.576
const RISE := 3.719
const UP := Vector3.UP
const TRIM := Color("414443")
const STEEL := Color("797d7b")
const CONCRETE := Color("87847b")
const LENS := Color("ffd096")

var _lining := ShaderMaterial.new()
var _rock := ShaderMaterial.new()
var _metal := ShaderMaterial.new()
var _runs := {}
var _prepared := false


func _init() -> void:
	_lining.shader = Lining
	_lining.set_shader_parameter("concrete",Road.WALK)
	_lining.set_shader_parameter("wear",Road.ROUGH)
	_rock.shader = Stone
	_rock.set_shader_parameter("rock",preload("cliff_side_diff_2k.jpg"))
	_rock.set_shader_parameter("strata",preload("cliff_side_nor_gl_1k.jpg"))
	_rock.set_shader_parameter("occlusion",preload("cliff_side_ao_1k.jpg"))
	_metal.shader = Finish


# One profile at every native section. Sections meet at exactly the same
# outer edges as the classic road's narrowed tunnel shoulders.
class Section:
	var mid: Vector3
	var side: Vector3
	var radius: float
	var shoulder: Vector2
	var distance: float
	var inner := PackedVector3Array()
	var rim := PackedVector3Array()
	var hill := PackedVector3Array()
	var normals := PackedVector3Array()
	var height := PackedFloat32Array()

	func _init(road: Road, i: int) -> void:
		var t := road.tiles[i]
		side = Vector3(cos(road.angle[i]),0,sin(road.angle[i]))
		mid = road.center[i]+side*((t[7]+t[8])*0.5*Road.LATERAL)
		radius = (t[8]-t[7])*0.5*Road.LATERAL
		shoulder = Vector2(t[5]-t[7],t[8]-t[6])*Road.LATERAL
		distance = t[0]*Road.STEP/256.0
		for col in range(-1,ARC+2):
			var a := PI*clampi(col,0,ARC)/ARC
			var x := -cos(a)
			var y := sin(a)
			var bottom := col<0 or col>ARC
			var n := (side*x*(RISE/radius)+UP*y).normalized()
			var p := mid+side*(radius*x)+UP*(-0.41 if bottom else SPRING+y*RISE)
			inner.append(p)
			rim.append(p+n*0.86)
			normals.append(-n)
			height.append(-0.41 if bottom else SPRING+minf(a,PI-a)*(RISE+radius)*0.5)
			# The western face falls away towards the sea. The ridge extends
			# inland on the opposite side, with strata running along the road.
			var rough := sin(distance*0.43+1.97*col)*0.86+sin(distance*0.236-1.41*col)*0.66
			var width := radius+5.611+(x+1.0)*6.654
			var cliff := x*width+rough*0.471
			var crest := 0.427+pow(maxf(0.0,y),0.732)*(17.98+2.71*sin(distance*0.078))+rough*1.396+x*1.54
			if bottom:
				crest = -9.9
			hill.append(mid+side*cliff+UP*crest)


# Groups of six segments survive rolling-window refreshes. When the player
# moves forward the builder only has to extend the leading edge.
func rebuild(road: Road) -> void:
	var seen := {}
	var i := 0
	while i+1<road.tiles.size():
		if road.tiles[i][11]!=3 or road.tiles[i+1][11]!=3:
			i += 1
			continue
		var first := i
		var entry := i>0 and road.tiles[i-1][11]!=3
		while i+1<road.tiles.size() and road.tiles[i+1][11]==3:
			i += 1
			if (road.tiles[i][0]>>8)%6==0:
				break
		var exit := i+1<road.tiles.size() and road.tiles[i+1][11]!=3
		var key := Vector3i(road.tiles[first][0],road.tiles[i][0],int(entry)+2*int(exit))
		seen[key] = true
		var part: MeshInstance3D = _runs.get(key)
		if not part or part.get_meta(&"start").distance_squared_to(road.center[first])>0.001:
			if part:
				part.queue_free()
			part = _segment(road,first,i,entry,exit)
			_runs[key] = part
			add_child(part)
	for key in _runs.keys():
		if not seen.has(key):
			_runs[key].queue_free()
			_runs.erase(key)
	if not _prepared and road.course==1 and road.route>=0:
		_prepared = true
		# "Next stop" skips the route preview. Register the three tunnel
		# materials at the grid, before the first portal enters the ring.
		if _runs.is_empty() and road.tiles.size()>1:
			var warm := _segment(road,0,1,true,true)
			warm.position.y = -128.
			add_child(warm)
			RenderingServer.frame_post_draw.connect(warm.queue_free,CONNECT_ONE_SHOT)


func _segment(road: Road, first: int, end: int, entry: bool, exit: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.set_meta(&"start",road.center[first])
	var vault := Geometry.new()
	var cliff := Geometry.new()
	var metal := Geometry.new()
	var a := Section.new(road,first)
	if entry:
		_portal(metal,cliff,a,a.side.cross(UP))
	for i in range(first,end):
		var b := Section.new(road,i+1)
		_shell(vault,cliff,a,b)
		_fittings(metal,node,a,b,road.tiles[i][0]>>8)
		a = b
	if exit:
		_portal(metal,cliff,a,UP.cross(a.side))
	var mesh := ArrayMesh.new()
	vault.append_to(mesh,_lining)
	cliff.append_to(mesh,_rock)
	metal.append_to(mesh,_metal)
	node.mesh = mesh
	return node


func _shell(vault: Geometry, cliff: Geometry, a: Section, b: Section) -> void:
	var start := vault.positions.size()
	for j in a.inner.size():
		vault.point(a.inner[j],a.normals[j],Color.WHITE,Vector2(a.height[j],a.distance))
		vault.point(b.inner[j],b.normals[j],Color.WHITE,Vector2(b.height[j],b.distance))
		if j==0:
			continue
		var k := start+j*2
		vault.join(k-2,k-1,k+1,k)
		var n := -(a.normals[j]+b.normals[j-1]).normalized()
		var tint := Color("bcae94")*(1.0+0.119*sin(j*6.475+a.distance*0.271))
		cliff.face(a.hill[j-1],b.hill[j-1],b.hill[j],a.hill[j],tint,n)


func _fittings(g: Geometry, node: MeshInstance3D, a: Section, b: Section, tile: int) -> void:
	for s: float in [-1.0,1.0]:
		var x := a.side*s
		var z := (b.mid-a.mid).normalized()
		var wall := a.mid+x*a.radius
		var next := b.mid+b.side*s*b.radius
		var inner := wall-x*a.shoulder[int(s>0.0)]
		var outer := next-b.side*s*b.shoulder[int(s>0.0)]
		var h := UP*0.187
		g.face(wall+h,next+h,outer+h,inner+h,Color("66665e"),UP)
		var ledge := h+UP*0.008
		g.face(inner+ledge,outer+ledge,outer+ledge+x*0.189,inner+ledge+x*0.189,CONCRETE,UP)
		g.face(wall+h,wall-UP*0.083,inner-UP*0.083,inner+h,TRIM,-z)
		g.face(inner+h,outer+h,outer-UP*0.063,inner-UP*0.063,CONCRETE,-x)
		for y: float in [2.724,3.143,3.244]:
			var p := wall+UP*y-x*0.066
			var q := next+UP*y-b.side*s*0.066
			g.tube(p,q,0.047,0.047,TRIM,6,Geometry.STEEL)
		var marker := inner+UP*0.141-x*0.013
		g.face(marker-z*0.138,marker+z*0.138,marker+z*0.138-UP*0.079,marker-z*0.138-UP*0.079,
			Color("ffa129"),-x,Geometry.GLASS,0.51)
		if tile%7==0:
			var center := wall+UP*1.161-x*0.108
			var d := z*0.278
			var v := UP*0.446
			g.face(center-d-v,center+d-v,center+d+v,center-d+v,Color("9a251c"),-x,Geometry.PAINT)
			g.face(center-d+v,center+d+v,center+d+v+x*0.131,center-d+v+x*0.131,TRIM,UP)
			g.face(center-d-v,center-d+v,center-d+v+x*0.131,center-d-v+x*0.131,TRIM,-z)
			g.disk(center-x*0.01,-x,0.132,Color("e7dccb"),12)
		if tile%2==0:
			var p := wall-x*(a.radius-2.506)+UP*(SPRING+3.078)
			var len := z*0.921
			var w := x*0.196
			g.face(p-w-len,p+w-len,p+w+len,p-w+len,TRIM,-UP,Geometry.STEEL)
			p -= UP*0.036
			g.face(p-w*0.77-len*0.93,p+w*0.77-len*0.93,p+w*0.77+len*0.93,p-w*0.77+len*0.93,
				LENS,-UP,Geometry.GLASS,3.78)
			for j: float in [-1.0,1.0]:
				var base := p+len*j*0.78
				g.tube(base,base+UP*0.502,0.046,0.046,TRIM,5,Geometry.STEEL)
	if tile%2==0:
		var lamp := OmniLight3D.new()
		lamp.position = a.mid+UP*5.274
		lamp.light_color = LENS
		lamp.light_energy = 3.354
		lamp.omni_range = 10.384
		lamp.omni_attenuation = 1.404
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 69.0
		lamp.distance_fade_length = 29.0
		node.add_child(lamp)
	if tile%4==0:
		var width := a.side.cross(UP)*0.082
		for j in range(1,a.inner.size()):
			var p := a.inner[j-1]+a.normals[j-1]*0.09
			var q := a.inner[j]+a.normals[j]*0.09
			var n := (a.normals[j]+a.normals[j-1]).normalized()
			g.face(p-width,q-width,q+width,p+width,Color("585851"),n)
			g.face(p+width,q+width,a.inner[j]+width,a.inner[j-1]+width,TRIM,width.normalized())


func _portal(g: Geometry, cliff: Geometry, frame: Section, front: Vector3) -> void:
	var bench := PackedVector3Array()
	for k in frame.inner.size():
		var v := frame.rim[k].lerp(frame.hill[k],0.417)
		var rough := 1.045*sin(frame.distance*0.321+k*4.86)
		var relief := -0.53+absf(frame.normals[k].dot(frame.side))*3.544
		bench.append(v+front*(relief+rough)+UP*rough*0.868)
	for j in range(1,frame.inner.size()):
		var a := frame.inner[j-1]
		var b := frame.inner[j]
		var c := frame.rim[j]
		var d := frame.rim[j-1]
		var n := (frame.normals[j-1]+frame.normals[j]).normalized()
		var h := front*0.483
		var stone := Color("b0a590")*(1.0+0.087*sin(j*6.91))
		g.face(a,b,b+h,a+h,CONCRETE,n)
		g.face(a+h,b+h,c+h,d+h,stone,front)
		g.face(c,d,d+h,c+h,CONCRETE,-n)
		if j>1 and j<frame.inner.size()-1:
			var offset := (b-a).normalized()*0.015
			g.face(a+h-offset+front*0.007,a+h+offset+front*0.007,
				d+h+offset+front*0.007,d+h-offset+front*0.007,TRIM,front)
		var p := frame.hill[j-1]
		var q := frame.hill[j]
		var normal := (front-n*0.291).normalized()
		var outer := Color("c1b095")*(0.89+0.11*sin(j*3.497))
		cliff.face(d,c,bench[j],bench[j-1],outer,normal)
		cliff.face(bench[j-1],bench[j],q,p,outer,normal)
	for side: float in [-1.0,1.0]:
		var x := frame.side*side
		var wall := frame.mid+x*frame.radius
		for k in 3:
			var center := wall+x*(4.015+1.047*k)+front*(1.632+1.911*k)-UP*0.959
			_outcrop(cliff,center,frame.side,front,3.453-k*0.596,k)
		var center := wall+x*0.425+front*0.516
		var w := x*0.272
		g.face(center-w,center+w,center+w+UP*2.493,center-w+UP*2.493,TRIM,front)
		for i in 5:
			var start := center+UP*(0.177+i*0.421)+front*0.017
			var stripe := UP*0.229
			g.face(start-w,start+w+UP*0.251,start+w+UP*0.251+stripe,start-w+stripe,
				Color("ffad19"),front,Geometry.PAINT,0.073)
		var root := wall+front*0.451
		var end := wall+front*3.11+x*1.341
		g.face(root-UP*0.558,end-UP*0.961,end+UP*0.834,root+UP*1.191,CONCRETE,-x)
		g.face(root+UP*1.191,end+UP*0.834,end+UP*0.834+x*0.375,root+UP*1.191+x*0.375,STEEL,UP)
		g.face(end-UP*0.961,end+UP*0.834,end+UP*0.834+x*0.375,end-UP*0.961+x*0.375,STEEL,front)



func _outcrop(g: Geometry, center: Vector3, across: Vector3, front: Vector3, size: float, salt: int) -> void:
	var start := g.positions.size()
	var count := 8
	for row in 3:
		var level := float(row-1)
		for j in count:
			var angle := TAU*(j+level*0.189)/count
			var n := across*cos(angle)+front*sin(angle)
			var width := 0.71+sin(457.174*j+salt)*0.119+0.165*(1.0-absf(level))
			var shape := n*(width-0.205*level)+UP*(level+0.321*sin(j*5.716+salt))
			var normal := (n+UP*level*0.67).normalized()
			g.point(center+shape*size,normal,Color("bdaf98"))
			if row>0:
				var p := start+row*count+j
				var q := start+row*count+(j+1)%count
				g.join(p,q,q-count,p-count)
	var apex := g.point(center+UP*size*1.235,UP,Color("d0c9bc"))
	for j in count:
		g.join(apex,apex-count+j,apex-count+(j+1)%count)
