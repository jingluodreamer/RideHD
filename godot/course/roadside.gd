extends Node3D

const Tour := preload("res://tour.gd")
const Challenge := preload("res://scenery/challenge.gd")
const Catalog := preload("res://scenery/scenery.gd")
const FinishGate := preload("res://scenery/finish_gate.gd")
const Road := preload("road.gd")
var catalog := Catalog.new()
var landmarks := preload("res://scenery/landmarks.gd").new()
var markers := preload("markers.gd").new()
var road: Road
var active: Dictionary = {}
var _generation := -1
var _built: Dictionary[int,Array] = {}
var _current: Array
var _poles: Dictionary[int,Transform3D] = {}
var _wire_start := 0
var _wire_end := 0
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
	_current.append(key)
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
		item = landmarks.make(kind.substr(1),variant) if kind.begins_with("@") else catalog.make(kind,variant)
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
	if kind=="@bridge":
		landmarks.stays(item,road,i)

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
	_current.append(key)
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
		_current.append(key)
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

func _guard(i: int, side: int, kind := "barrier") -> void:
	var j := i+1
	var k := 7 if side<0 else 8
	var t := road.tiles[i]
	var x := float(t[k]+side*t[16])
	var next := road.tiles[j]
	var other := road.edge(j,side)+side*Tour.RAIL_OFFSET
	if kind=="parapet":
		x = side*Tour.BRIDGE_CENTER/Road.LATERAL
		other = x
	elif kind=="embankment":
		x = road.edge(i,side)+side*Tour.QUAY_OFFSET/Road.LATERAL
		other = road.edge(j,side)+side*Tour.QUAY_OFFSET/Road.LATERAL
	var a := road.at(t[0],x).origin
	var b := road.at(next[0],other).origin
	var key := Vector3i(t[0],side,"barrier".hash())
	_current.append(key)
	if not active.has(key):
		var barrier := catalog.make("barrier") if kind=="barrier" else landmarks.make(kind,0)
		add_child(barrier)
		active[key] = barrier
	var delta := b-a
	var length := 5.32 if kind=="embankment" else 4.
	var pose := Basis.looking_at(delta,Vector3.UP).scaled_local(Vector3(1.,1.,(delta.length()+.048)/length))
	active[key].transform = Transform3D(pose,(a+b)*.5)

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

func _world(i: int, side: int, n: int, x: float, v: int, size: float, rot: float) -> void:
	var tile := (road.tiles[i][0]-Road.TRACK_START)>>8
	if road.route>=Tour.CHALLENGE:
		Challenge.place(self,road.route,tile,i,side,n,x,v,size,rot)
		return
	var at := side/Road.LATERAL
	var toward := -side*PI*.5
	match road.route:
		Tour.SHANGHAI:
			if side<0:
				_guard(i,side,"embankment")
				if tile%5==0:
					_put("@office",i,x+at*89.,v,1.51,-5.,toward)
				if posmod(tile,143)==42:
					_put("@pearl",i,x+at*49.,0,.89,-3.2)
				if n%7==4:
					_put("@light",i,x+at*1.46,0,.81,.03,toward)
			else:
				if n%3==0:
					_put("@bund",i,x+at*11.,v,.94,0.,toward)
				if n%5==0:
					_put("@office",i,x+at*26.,v,1.59,-1.,toward)
				if n%8==2:
					_put("@river_sign",i,x+at*3.27,n/8,1.,0.,-.63)
				elif n%4==1:
					_put("@light",i,x+at*1.49,1,1.,0.,toward)
				if posmod(tile,159)==61:
					_put("@arch",i,0.,0)
		Tour.CHONGQING:
			var zone := posmod(tile,108)
			var overpass := zone<25 and zone>18
			if side>0 and zone==22:
				_put("@viaduct",i,0.,0)
			if side>0 and zone==72:
				_put("@arch",i,0.,0)
			if not overpass:
				if n%3==0 and (side>0 or zone<54):
					_put("@flats",i,x+at*(12.8 if zone<57 else 17.3),v,.94,1.4 if side>0 else -2.8,toward)
				if n%5==2:
					_put("@flats",i,x+at*31.,v+1,1.51,6.7 if side>0 else -6.,toward)
				if n%5==0:
					_put("lamp",i,x+at*1.44,int(side<0))
				elif n%4==0:
					_put("oak",i,x+at*5.6,v,size*.83,.08,rot)
				elif n%3==1:
					_put("bush",i,x+at*3.82,v,size,.08,rot)
		Tour.ZHANGJIAJIE:
			if n%4==1:
				_put("@pillar",i,x+at*(12.8+v*1.97),v,size,-1.3,rot)
			if n%7==2:
				_put("@pillar",i,x+at*39.,v+1,1.66,-2.,rot)
			if n%3==0:
				_put("pine",i,x+at*6.63,v,size*.73,-.13,rot)
			elif n%2==0:
				_put("rock",i,x+at*4.61,v,size,-.23,rot)
			else:
				_put("bush",i,x+at*4.75,v,size,-.03,rot)
		Tour.DUNHUANG:
			if n%8==0:
				_put("@dune",i,x+at*31.,v,.86,-.5,.04*sin(tile))
			if n%12==3:
				_put("@dune",i,x+at*75.,v+1,1.63,-3.,.28)
			if n%46==38:
				_put("@beacon",i,x+at*9.21,v,1.06,1.18,-side*.42)
			if n%8==4:
				_put("@flag",i,x+at*3.86,v,1.,0.,toward*.45)
			elif n%3==0:
				_put("bush",i,x+at*5.29,v,size*.44,-.07,rot)
		Tour.XIAMEN:
			if side<0:
				if posmod(tile,79)==19:
					_put("@lighthouse",i,x+at*6.93,0,1.27,0.,.23)
				elif n%10==5:
					_put("palm",i,x+at*4.92,v,.83*size,.01,rot)
			else:
				if n%3==1 and n%38<27:
					_put("@villa_roof",i,x+at*11.81,v,size,.39,toward)
				elif n%3==1:
					_put("rock",i,x+at*10.6,v,size*2.4,-.37,rot)
				if n%4==0:
					_put("palm",i,x+at*4.73,v,size,.03,rot)
				elif n%2==1:
					_put("bush",i,x+at*4.56,v,size*.81,.05,rot)
		Tour.TOKYO, Tour.VEGAS:
			var vegas := road.route==Tour.VEGAS
			var bay := posmod(tile,420)
			if not vegas and Tour.bay_bridge(tile):
				_guard(i,side,"parapet")
				if side==1 and bay in [98,116,134,344,362]:
					_put("@bridge",i,0.,0)
				if tile%2==0:
					_put("@light",i,x+at*1.51,0,.55,0.,toward)
				if tile%7==0:
					_put("@office",i,x+at*79.,v,1.49,-6.,toward)
				return
			if side<0 and Tour.quay(road.route,tile):
				_guard(i,side,"embankment")
				if bay in [193,221,250]:
					_put("@crane",i,x+at*11.7,0,1.,-.65)
				if bay in [205,237]:
					_put("@freighter",i,x+at*26.7,v,1.,-1.65)
				if tile%8==1:
					_put("@office",i,x+at*86.,v,1.36,-5.,toward)
				if tile%5==0:
					_put("@light",i,x+at*1.54,0,.63,0.,toward)
				return
			# Leave an approach plaza so the tower and wheel are visible
			# before passing them. The far blocks stay behind the skyline.
			var strip := posmod(tile,171)
			var plaza := vegas and side>0 and strip>=8 and strip<=31
			if not vegas and side<0:
				if bay in [18,71,175,312]:
					_put("@express",i,0.,0)
				plaza = bay>=14 and bay<=33
			if plaza:
				if vegas and strip==25:
					match posmod(tile/171,3):
						0: _put("@wheel",i,x+at*21.,0,1.,0.,-.58)
						1: _put("@pyramid",i,x+at*28.,0,1.,-.47,-.36)
						2: _put("@pavilion",i,x+at*21.,0,1.17,-1.)
				elif not vegas and bay==29:
					_put("@mast",i,x+at*20.,0,1.17)
				if n%6==1:
					_put("@light",i,x+at*2.84,2 if vegas else 0,.74,0.,toward)
				if n%5==0:
					_put("@hotel" if vegas else "@office",i,x+at*52.,v,1.2,-1.,toward)
				return
			if n%3==0:
				if n%21==0:
					_put("shop",i,x+at*14.,v,.94,-.14,toward)
				else:
					_put("@hotel" if vegas else "@office",i,x+at*(14.+.63*(v%3)),v,1.,0.,toward)
			if n%5==1:
				_put("@hotel" if vegas else "@office",i,x+at*33.,v+1,1.62,-.4,toward)
			if n%5==0:
				_put("@light",i,x+at*1.44,int(side<0)+2*int(vegas),1.,0.,toward)
			if n%8==3:
				_put("@casino" if vegas else "@board",i,x+at*(5.08 if vegas else 2.53),n/8,1.,0.,-side*.47)
			if vegas and n%4==1 and n%8!=1:
				_put("palm",i,x+at*2.98,v,size,.09,rot)
			elif n%5==2:
				_put("bush",i,x+at*3.82,v,size*.87,.09,rot)
		Tour.ALPS:
			if side>0 and n%44==17:
				_put("@pass",i,x+at*3.45,0,1.,0.,-.34)
		Tour.MOROCCO:
			if side==1 and posmod(tile,119)==16:
				_put("@gate",i,0.,0)
			if n%4==0:
				_put("@mesa",i,x+at*(15.6+v*.98),v,size,-.47,rot)
			if n%6==0:
				_put("@mesa",i,x+at*(35.+v*.61),v+1,size*1.81,-1.4,rot)
			if n%7==2:
				_put("palm",i,x+at*5.68,v,size,-.04,rot)
			elif n%3==1:
				_put("bush",i,x+at*4.8,v,size*.61,-.1,rot)
		Tour.AEGEAN:
			if side>0:
				if n%27==6:
					_put("@mill",i,x+at*5.51,0,1.11,0.,-.34)
				elif n%3==0 and n%33<23:
					_put("@villa",i,x+at*10.,v,size,.015,toward)
				if n%4==1 and n%33<23:
					_put("@villa",i,x+at*19.,v+1,1.29,3.4,toward)
				if n%33>=23 and n%3==0:
					_put("rock",i,x+at*9.4,v,size*2.1,-.14,rot)
				if n%5==1:
					_put("bush",i,x+at*4.61,v,size,.02,rot)
			elif n%23==2:
				_put("@mill",i,x+at*6.05,0,.91,.02,.24)

func populate(track: Road) -> void:
	road = track
	# Overlapping sections keep their world pose. Retain their scenery
	# until they leave the ring, including gaps at junctions and tunnels.
	var reset := _generation!=road.generation
	_generation = road.generation
	var start := road.tiles[3][0]>>8
	# Leave six complete sections beyond the last Tokyo pylon for its stays.
	var tail := 6 if road.route==Tour.TOKYO else 3
	var end := road.tiles[-1-tail][0]>>8
	for tile in _built.keys():
		if reset or tile<start or tile>end:
			for key in _built[tile]:
				active[key].queue_free()
				active.erase(key)
			_built.erase(tile)
			_poles.erase(tile)
	var poles: Array[Transform3D] = []
	for i in range(3,road.tiles.size()-tail):
		var t := road.tiles[i]
		var tile := t[0] >> 8
		if _built.has(tile):
			if _poles.has(tile):
				poles.append(_poles[tile])
			continue
		_current = []
		_built[tile] = _current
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
			if road.route>=Tour.WORLD:
				_world(i,sign_x,n,x,variant,size,offset)
				if road.route!=Tour.ALPS:
					if road.course!=0 and absi(t[1])>=8 and signi(t[1])!=sign_x and n%3==0:
						_put("chevron",i,x+sign_x*115.,int(t[1]<0))
					continue
			if road.course == 0:
				if n%5 == 0 and t[34]==0:
					_put("lamp",i,x+sign_x*93.,int(sign_x<0))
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
					_poles[tile] = active[Vector3i(t[0],int(at),"pole".hash())].transform
					poles.append(_poles[tile])
				if absi(t[1])>=13 and signi(t[1])!=sign_x and n%2==0:
					_put("chevron",i,x+sign_x*104.,int(t[1]<0),1.)
				elif n%18==5 and sign_x>0 and absi(road.tiles[i+3][1])>5 and tile>58:
					_put("sign",i,x+sign_x*185.,int(road.tiles[i+3][1]<0))
	var first := _poles.keys().front() as int if not _poles.is_empty() else 0
	var last := _poles.keys().back() as int if not _poles.is_empty() else 0
	if reset or first!=_wire_start or last!=_wire_end:
		_wire_start = first
		_wire_end = last
		_cables(poles)
