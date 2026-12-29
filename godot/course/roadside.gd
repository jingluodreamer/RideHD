extends Node3D

const Catalog := preload("res://scenery/scenery.gd")
const FinishGate := preload("res://scenery/finish_gate.gd")
const Road := preload("road.gd")
var catalog := Catalog.new()
var markers := preload("markers.gd").new()
var road: Road
var active: Dictionary = {}
var _seen: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _slick_surface := PlaneMesh.new()
var _wire_mesh := MeshInstance3D.new()
var _cable_skin := StandardMaterial3D.new()

func _init() -> void:
	var slick := ShaderMaterial.new()
	slick.shader = preload("slick.gdshader")
	slick.set_shader_parameter("abrasion",Road.ROUGH)
	slick.set_shader_parameter("gravel",Road.ROCK)
	_slick_surface.size = Vector2(2.82,4.7)
	_slick_surface.material = slick
	add_child(_wire_mesh)
	_wire_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cable_skin.albedo_color = Color("313032")
	_cable_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wire_mesh.material_override = _cable_skin

func _put(kind: String, i: int, lane: float, variant: int, scale_factor := 1., height := 0., rot := 0.) -> void:
	var t := road.tiles[i]
	var key := Vector3i(t[0],int(lane),kind.hash())
	_seen[key] = true
	var item: MeshInstance3D = active.get(key)
	var gap := maxf(t[5]-lane,lane-t[6])*Road.LATERAL
	if item == null:
		# Use single stones on narrow verges, and keep low boughs out of the chase view.
		if kind=="rock" and gap<2.1:
			variant = 3*(variant%2)
		elif kind=="pine":
			if road.shared_verge(i):
				var local := lane-t[39]*(1 if t[19]==0 else -1)
				gap = minf(gap,maxf(t[21]-local,local-t[22])*Road.LATERAL)
			variant = variant%4 + (4 if gap<4.6 else 0)
		item = catalog.make(kind,variant)
		add_child(item)
		active[key] = item
		item.visibility_range_end = 305. if kind != "bush" else 118.
		item.visibility_range_end_margin = 12.
	var size := Vector3.ONE*scale_factor
	if kind=="rock":
		# A collision centre may sit less than half a metre off the road.
		# Fit the mesh around that exact point, allowing for bends and lane tapers.
		var radius: float = item.mesh.get_meta(&"radius")
		size.x = minf(size.x,.89*gap/radius)
		size.z = size.x
		size.y = minf(size.y,1.46*gap)
		height = maxf(height,-.22*size.y)
	var z := t[0]
	# Signs sit between tile centres so their posts clear fixed rocks and trunks.
	if kind in ["chevron","sign"]:
		var side := -1 if lane<t[4] else 1
		z -= 128
		lane += .5*(road.edge(i-1,side)-road.edge(i,side))
	var base := road.at(z,lane,height)
	var pose := Basis(Vector3.UP,rot-road.angle[i])
	item.transform = Transform3D(pose.scaled_local(size),base.origin)

# Place the threshold near the verge, with room under the uphill windows.
# A level foundation reaches down into the slope on the opposite side.
func _floor(i: int, lane: float, side: int, half_width: float, half_depth: float, sill: float) -> float:
	var distance := side*half_depth/Road.LATERAL
	var entry := road.shoulder_height(i,lane-distance)
	var back := road.shoulder_height(i,lane+distance)
	var pitch := maxf(-road.tiles[i-1][2],road.tiles[i][2])*Road.HEIGHT/Road.STEP
	return maxf(entry+.04,maxf(entry,back)+pitch*half_width-sill)

func _marker(i: int, lane: float, kind: int, centered := true) -> void:
	var z := road.tiles[i][0]
	var key := Vector3i(z,int(lane),"marker".hash()+kind)
	_seen[key] = true
	if not active.has(key):
		var item := markers.make(kind)
		add_child(item)
		active[key] = item
	var anchor := road.at(z,lane)
	if centered:
		anchor = anchor.interpolate_with(road.at(z+256,lane),.5)
	anchor.origin.y += road.shoulder_height(i,lane)
	active[key].transform = anchor

func _hazards(i: int) -> void:
	var t := road.tiles[i]
	for j in mini(2,t[23]):
		var lane := t[25+2*j]
		var kind := t[35+j]
		if kind < 3:
			_marker(i,lane,kind)
			continue
		# Kinds 3..11 change traction for 1, 2 or 3 seconds. Their art must
		# sit flush on the road, including on the crest of a steep grade.
		var key := Vector3i(t[0],lane,"spill".hash())
		_seen[key] = true
		var stain: MeshInstance3D = active.get(key)
		if not stain:
			stain = MeshInstance3D.new()
			stain.mesh = _slick_surface
			stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(stain)
			active[key] = stain
		var first := road.at(t[0],lane).origin
		var last := road.at(t[0]+256,lane).origin
		stain.transform = Transform3D(Basis.looking_at(last-first,Vector3.UP),(first+last)*.5+Vector3.UP*.016)
		stain.set_instance_shader_parameter("substance",floorf(kind/3.)-1.)
		stain.set_instance_shader_parameter("variant",float(t[0]%143))

func _guard(i: int, side: int) -> void:
	var j := i+1
	var k := 7 if side<0 else 8
	var t := road.tiles[i]
	var x := float(t[k]+side*t[16])
	var next := road.tiles[j]
	var a := road.at(t[0],x).origin
	var b := road.at(next[0],next[k]+side*next[16]).origin
	var key := Vector3i(t[0],side,"barrier".hash())
	_seen[key] = true
	if not active.has(key):
		var barrier := catalog.make("barrier")
		add_child(barrier)
		active[key] = barrier
	var delta := b-a
	active[key].transform = Transform3D(Basis.looking_at(delta,Vector3.UP).scaled_local(Vector3(1.,1.,delta.length()*.25+.012)),(a+b)*.5)

func _cables(poles: Array[Transform3D]) -> void:
	if poles.size()<2:
		_wire_mesh.mesh = null
		return
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(poles.size()-1):
		if poles[i].origin.distance_squared_to(poles[i+1].origin)>2600:
			continue
		for x: float in [-1.02,0.,1.02]:
			var p := Vector3(x,9.66,.154)
			var a := poles[i]*p
			var b := poles[i+1]*p
			var previous := a
			for j in range(1,10):
				var u := j/9.
				var point := a.lerp(b,u)-Vector3.UP*3.5*u*(1.-u)
				for k in [previous,point,point+Vector3.UP*.022,previous,point+Vector3.UP*.022,previous+Vector3.UP*.022]:
					strip.add_vertex(k)
				previous = point
	_wire_mesh.mesh = strip.commit()

func populate(track: Road) -> void:
	road = track
	_seen.clear()
	var poles: Array[Transform3D] = []
	for i in range(3,road.tiles.size()-3):
		var t := road.tiles[i]
		var tile := t[0] >> 8
		if t[23]:
			_hazards(i)
		if t[11] == 3:
			continue
		for sign_x: int in [-1,1]:
			var x := road.edge(i,sign_x)
			var toward := -sign_x*PI*.5
			var n := tile+int(sign_x>0)*7
			_rng.seed = 995*tile+sign_x*218
			var variant := int(_rng.randi()%8)
			var size := _rng.randf_range(.84,1.12)
			var offset := _rng.randf_range(.0,TAU)
			# While the two arms share the view, grow the same trees on both
			# outer verges. Choosing the other road must not swap the forest.
			var other := t[18]==2 and (t[20]-t[4])*sign_x>0
			if other:
				if not road.shared_verge(i):
					continue
				x = t[21 if sign_x<0 else 22]+sign_x*t[39]
			var rail := not other and t[13]==5 and (t[15] & (1 if sign_x<0 else 2)) != 0
			if rail:
				_guard(i,sign_x)
			var crossing := t[13] in [1,2,3,4]
			if crossing:
				continue
			# Scenery runs with collision boxes are placed at their source
			# lateral coordinates, before the decorative background layers.
			if not other and t[34] and t[29]>0:
				for j in mini(4,t[29]):
					var lane := t[30+j]
					if signi(lane-t[4]) != sign_x or absf(lane-x)>600.:
						continue
					if lane>=t[5] and lane<=t[6]:
						_marker(i,lane,2)
					elif FinishGate.marker_clearance(t,lane)>0.:
						_marker(i,lane,2,false)
					elif road.course==0:
						_put("lamp" if t[28]%2 else "pole",i,lane,int(sign_x<0),1.,0.)
					else:
						_put("rock" if t[28]%3 else "pine",i,lane,variant,size*.76,-.08,offset)
			if road.course == 0:
				if n%5 == 0 and t[34]==0:
					_put("lamp",i,x+sign_x*62.,int(sign_x<0))
				if n%3 == 0:
					var building := "shop" if variant<2 else "block"
					# Keep the awnings beyond the outer verge and the five-metre
					# camera orbit used when running back to the bike.
					var setback := 938. if building=="shop" else 1047.
					_put(building,i,x+sign_x*setback,variant,.98,-.22,toward)
				if n%7 == 0:
					_put("block",i,x+sign_x*1810.,variant+2,1.36,-1.5,toward)
				if n%3 == 1:
					if n%9==1:
						_put("oak",i,x+sign_x*383.,variant,size,.075,offset)
					else:
						_put("palm",i,x+sign_x*156.,variant,size,.075,offset)
				elif n%5 == 0:
					_put("bush",i,x+sign_x*198.,variant,size*.78,.08,offset)
			elif road.course == 1:
				if n%3 == 1:
					_put("rock",i,x+sign_x*181.,variant,size*.88,-.31,offset)
				_put("pine",i,x+sign_x*(238.+variant*54.),variant,size*1.28,-.1,offset)
				if n%2 == 0:
					_put("pine",i,x+sign_x*(850.+variant*96.),variant+1,size*1.85,.5,offset)
				if n%3 != 1:
					_put("bush",i,x+sign_x*265.,variant,size,0.,offset)
			elif road.course == 2:
				# A rider can slide beyond the rail before the camera swings
				# around to look back at the bike. Keep the garden clear.
				if n%5 == 1:
					if other:
						continue
					var home := x+sign_x*(1100. if rail else 917.)
					var level := _floor(i,home,sign_x,5.43,3.77,.88)
					# Use stepped, windowed facades where the drive would hang above grade.
					var steep := absi(t[2])>26 or level-road.shoulder_height(i,home-sign_x*245.)>.25
					_put("house",i,home,variant|1 if steep else variant,1.,level,toward)
				elif n%2 == 0:
					var tree := x+sign_x*(600.+14.*variant if rail else 220.+35.*variant)
					var base := road.shoulder_height(i,tree)-.16 if rail else -.04
					_put("oak" if n%6 else "pine",i,tree,variant,size,base,offset)
				else:
					var shrub := x+sign_x*(510. if rail else 245.)
					var base := road.shoulder_height(i,shrub) if rail else 0.
					_put("bush",i,shrub,variant,size*(.94 if rail else 1.4),base,offset)
			elif road.course == 3:
				if n%22 == 0:
					var barn := x+sign_x*1140.
					var level := _floor(i,barn,sign_x,5.66,7.12,2.13)
					_put("barn",i,barn,variant,1.15,level,toward)
				if n%55 == 3:
					_put("tower",i,x+sign_x*2160.,variant,1.1,-.6)
				if n%7 == 0:
					_put("oak",i,x+sign_x*(300.+54.*variant),variant,size,-.05,offset)
				if n%2:
					_put("bush",i,x+sign_x*310.,variant,size*.84,0.,offset)
			else:
				if sign_x>0 and n%2==0:
					_put("rock",i,x+sign_x*470.,variant,size*2.,-.35,offset)
				if n%5 == 0:
					if sign_x<0:
						_put("palm",i,x-235.,variant,size,-.05,offset)
					else:
						_put("oak",i,x+417.,variant,size,road.shoulder_height(i,x+417.)-.05,offset)
				elif n%2 == 0:
					_put("bush",i,x+sign_x*282.,variant,size*.68,0.,offset)
			if road.course != 0 and not other:
				if n%7==2 and sign_x==1:
					var at := x+sign_x*272.
					_put("pole",i,at,0)
					poles.append(active[Vector3i(t[0],int(at),"pole".hash())].transform)
				if absi(t[1])>=13 and signi(t[1])!=sign_x and n%2==0:
					_put("chevron",i,x+sign_x*104.,int(t[1]<0),1.)
				elif n%18==5 and sign_x>0 and absi(road.tiles[i+3][1])>5 and tile>58:
					_put("sign",i,x+sign_x*185.,int(road.tiles[i+3][1]<0))
	_cables(poles)
	for key in active.keys():
		if not _seen.has(key):
			active[key].queue_free()
			active.erase(key)
