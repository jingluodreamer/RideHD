extends Node3D
# Rebuild only after Road.update_ring() accepted a new native tile window.
const Road = preload("res://course/road.gd")
const Geometry = preload("geometry.gd")
const Finish = preload("road_finish.gdshader")
const Junction = preload("junction.gdshader")
const Gate = preload("finish_gate.gd")
const Tunnels = preload("tunnels.gd")

var _crossings := MeshInstance3D.new()
var _gate := Gate.new()
var _tunnels := Tunnels.new()
var _surface := ShaderMaterial.new()
var _detail := MeshInstance3D.new()
var _trim := ShaderMaterial.new()


func _init() -> void:
	_trim.shader = Finish
	_surface.shader = Junction
	_surface.set_shader_parameter("asphalt",Road.ASPHALT)
	_surface.set_shader_parameter("wear",Road.ROUGH)
	_crossings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crossings)
	add_child(_detail)
	add_child(_gate)
	add_child(_tunnels)


func rebuild(road: Node3D, finish: int) -> void:
	var route := road as Road
	_intersections(route)
	_gate.place(route,finish)
	_tunnels.rebuild(route)


func _inside(t: PackedInt32Array) -> bool:
	# GetEventFlags in TILESTATE.C marks only the traversable middle rows
	# with 0x20. The preceding and trailing rows are the stop-line approaches.
	return t[13]>=1 and t[13]<=3 and (t[14]&0x20)!=0


func _intersections(road: Road) -> void:
	var geometry := Geometry.new()
	var trim := Geometry.new()
	var i := 0
	while i<road.tiles.size():
		if not _inside(road.tiles[i]):
			i += 1
			continue
		var first := i
		while i<road.tiles.size() and _inside(road.tiles[i]):
			i += 1
		if first==0 or i+1>=road.tiles.size():
			continue
		_crossing(road,geometry,first,i)
		if road.course==4:
			_pier(road,trim,first,i)
		elif road.course==0:
			_corners(road,trim,first,i)
	if trim.positions.is_empty():
		_detail.mesh = null
	else:
		var pieces := ArrayMesh.new()
		trim.append_to(pieces,_trim)
		_detail.mesh = pieces
	if geometry.positions.is_empty():
		_crossings.mesh = null
		return
	_surface.set_shader_parameter("urban",road.course==0)
	var mesh := ArrayMesh.new()
	geometry.append_to(mesh,_surface)
	_crossings.mesh = mesh


func _crossing(road: Road, g: Geometry, first: int, end: int) -> void:
	# Traffic uses the same full tile per lane as UpdateTrafficLightPhase.
	# Matching the pavement's diagonals keeps paint flush over crests.
	var meta := Color((end-first)*0.25,road.tiles[first][13]/3.0,0.0)
	var mid := (first+end)*0.5
	var start := g.positions.size()
	for k in range(first-1,end+2):
		var t := road.tiles[k]
		var left := float(t[5]-t[4])*Road.LATERAL
		var right := float(t[6]-t[4])*Road.LATERAL
		var side := Vector3(cos(road.angle[k]),0,sin(road.angle[k]))
		var normal := side.cross(Vector3(side.z*Road.STEP,t[2]*Road.HEIGHT,-side.x*Road.STEP)).normalized()
		var edges := Vector2(left,right)
		var course_z := (k-mid)*Road.STEP
		var row := [left-35.0,left-23.0,left-12.0,left-5.0,left-3.55,left-0.32,left-0.08,left,
			right,right+0.08,right+0.32,right+3.55,right+5.0,right+12.0,right+23.0,right+35.0]
		var stride := row.size()
		for col in stride:
			var x: float = row[col]
			var pos := road.center[k]+side*(x+t[4]*Road.LATERAL)+Vector3.UP*0.008
			var j := g.point(pos,normal,meta,Vector2(x,course_z))
			g.edges.append(edges)
			if col>0 and j>=start+stride:
				if k==first or k==end+1:
					if col!=8:
						continue
				g.join(j-stride-1,j-1,j,j-stride)


func _edge(road: Road, i: int, side: int, distance: float) -> Vector3:
	var lane := road.edge(i,side)+side*distance/Road.LATERAL
	return road.at(road.tiles[i][0],lane).origin


func _corners(road: Road, g: Geometry, first: int, end: int) -> void:
	# Small approach plates and curb drains sit on the sidewalk's 12.5 cm
	# ramp. Both use the exact neighboring section instead of a flat decal.
	for side: int in [-1,1]:
		for i: int in [first,end]:
			var next := i-1 if i==first else i+1
			var up := Vector3.UP
			var a := _edge(road,i,side,0.17)+up*0.013
			var b := _edge(road,i,side,1.77)+up*0.013
			var c := _edge(road,next,side,1.77)+up*0.138
			var d := _edge(road,next,side,0.17)+up*0.138
			var near_left := a.lerp(d,0.033)
			var near_right := b.lerp(c,0.033)
			var far_left := a.lerp(d,0.138)
			var far_right := b.lerp(c,0.138)
			g.face(near_left,near_right,far_right,far_left,Color("ba8436"),up)
			var width := (far_right-far_left)*0.138
			var p := a.lerp(d,0.331)
			var q := a.lerp(d,0.475)
			g.face(p,q,q+width,p+width,Color("222629"),up,Geometry.STEEL)
			for j in 8:
				var h := p.lerp(q,(j+0.4)/8.0)+up*0.011
				var strip := (q-p)*0.051
				g.face(h,h+width,h+width+strip,h+strip,Color("73716c"),up,Geometry.STEEL)


func _pier(road: Road, g: Geometry, first: int, end: int) -> void:
	# The coastal road sits against a cliff. The west side of a crossing
	# carries traffic above the water on a piled, fenced concrete deck.
	const UP := Vector3.UP
	const PIER := Color("8f8a7e")
	const RUST := Color("4a453e")
	const DEPTH := 36.0
	for i in range(first,end):
		var a := _edge(road,i,-1,5.16)
		var b := _edge(road,i,-1,35.0)
		var c := _edge(road,i+1,-1,35.0)
		var d := _edge(road,i+1,-1,5.16)
		var height := UP*0.674
		var outward := (b-a).normalized()
		g.face(a-height,b-height,c-height,d-height,PIER,-UP)
		g.face(b-height,b,c,c-height,PIER,outward)
		_railing(g,b,c,outward,3)
	for i: int in [first,end]:
		var a := _edge(road,i,-1,5.126)
		var b := _edge(road,i,-1,35.0)
		var forward := (b-a).normalized()
		var n := UP.cross(forward)*(1.0 if i==first else -1.0)
		g.face(a-UP*0.731,b-UP*0.731,b,a,PIER,n)
		_railing(g,a,b,n,13)
		for distance: float in [7.04,14.17,21.22,28.33,34.37]:
			var cap := _edge(road,i,-1,distance)-n*0.624-UP*0.44
			g.tube(cap,cap-UP*DEPTH,0.493,0.523,PIER,9)
			g.tube(cap-UP*0.111,cap-UP*0.723,0.622,0.522,RUST,9,Geometry.STEEL)
			if distance<32.0:
				g.tube(cap-UP*3.636,cap+forward*2.499,0.119,0.119,RUST,6,Geometry.STEEL)
			if distance>8.0:
				g.tube(cap-UP*3.636,cap-forward*2.499,0.119,0.119,RUST,6,Geometry.STEEL)


func _railing(g: Geometry, a: Vector3, b: Vector3, n: Vector3, parts: int) -> void:
	var steel := Color("858989")
	var high := Vector3.UP
	for height: float in [0.31,0.715]:
		g.tube(a+high*height,b+high*height,0.061,0.061,steel,6,Geometry.STEEL)
	for j in parts+1:
		var p := a.lerp(b,j/float(parts))
		g.tube(p-high*0.261,p+high*0.81,0.078,0.078,Color("565652"),6,Geometry.STEEL,true)
		g.disk(p+high*0.678-n*0.086,-n,0.046,Color("fdba42"),7,Geometry.GLASS,0.179)
