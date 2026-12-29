extends Node3D

const Garage := preload("res://garage/showroom.gd")
const Coast := preload("res://coast/coast.gd")
const Road := preload("res://course/road.gd")
const Person := preload("res://rider/bystander.gd")
const SignalHead := preload("res://course/signal.gd")
const Light := preload("res://course/daylight.gd")
const Scenery := preload("res://course/roadside.gd")
const Verge := preload("res://scenery/verge.gd")
const Structures := preload("res://scenery/structures.gd")
const Horizon := preload("res://course/horizon.gd")
const Racer := preload("res://racer.gd")
const Tour := preload("res://tour.gd")
const Core := preload("res://core.gd")
const Arrest := preload("res://rider/arrest.gd")
const BUSTED := 4
var arrest: Arrest
var road := Road.new()
var sky := Light.new()
var weather := preload("course/precipitation.gd").new()
var roadside := Scenery.new()
var structures := Structures.new()
var verge := Verge.new()
var hills := Horizon.new()
var coast := Coast.new()
var camera_focus := CameraAttributesPractical.new()
var riders: Dictionary[int,Racer] = {}
var traffic := {}
var player: Racer
var course := -1
var boosting := false
var data := PackedInt32Array()
var mounted := false
var clock := 0.
var menu := false
var wide_view := false
var steady_view := false
var _distance_mix := 0.
var _camera_lane := 0.
var _camera_roll := 0.
var _camera_pitch := 0.
var _camera_fov := 48.
var _chase_yaw := 0.
var _on_foot := 0.
var _tumble_view := 0.
var grid_view := 0.
var _grid_side := 1.
var _serial := -1
var _warmup := Thread.new()
var _bike_packets: Dictionary[int,PackedInt32Array] = {}
var _object_packets: Array[PackedInt32Array] = []

func _init() -> void:
	add_child(sky)
	add_child(weather)
	add_child(road)
	add_child(roadside)
	add_child(structures)
	add_child(verge)
	add_child(hills)
	add_child(coast)
	camera_focus.dof_blur_far_enabled = true
	camera_focus.dof_blur_far_distance = 6.
	camera_focus.dof_blur_far_transition = 12.
	camera_focus.dof_blur_amount = .14

func _enter_tree() -> void:
	_warmup.start(Racer.build_field)

func _exit_tree() -> void:
	roadside.catalog.finish_traffic()
	if _warmup.is_started():
		_warmup.wait_to_finish()

func _select(index: int, route: int) -> void:
	if arrest:
		arrest.hide()
		arrest.queue_free()
		arrest = null
		sky.camera.attributes = null
	# Racer slots are reused between races. Retire their poses, skid marks
	# and vehicle transforms together, keeping the shared model caches.
	for collection in [riders,traffic]:
		for actor: Node3D in collection.values():
			actor.hide()
			actor.queue_free()
		collection.clear()
	player = null
	_bike_packets.clear()
	_object_packets.clear()
	_camera_fov = 48.
	if showroom_floor and showroom_floor.visible:
		showroom_floor.hide()
		for outside in [road,roadside,structures,verge,hills]:
			outside.show()
	course = index
	verge.sightline(Vector3.ZERO,Vector3.ZERO,false)
	road.configure(index,route)
	sky.select(index,route)
	weather.select(route)
	hills.select(index,route)
	roadside.catalog.climate(route)
	verge.visible = route not in [Tour.MOROCCO,Tour.DUNHUANG,Tour.ICELAND]
	coast.visible = index==4
	mounted = false
	_chase_yaw = 0.
	_on_foot = 0.
	_tumble_view = 0.
	_camera_roll = 0.
	clock = 0.

func receive(words: PackedInt32Array) -> void:
	if _warmup.is_started():
		Racer.install_field(_warmup.wait_to_finish())
	var start := Core.HEADER + words[20]*Core.BIKE + words[21]*Core.OBJECT
	if course != words[2] or road.route!=words[23] or menu or _serial>words[1] or (arrest and words[6]!=BUSTED):
		_select(words[2],words[23])
		if words[23]!=Tour.SPRINT:
			roadside.catalog.prepare_traffic(course)
	if exhibition:
		exhibition.hide()
	if menu:
		sky.camera.attributes = null
	menu = false
	_serial = words[1]
	data = words
	if road.update_ring(words,start,words[22],words[12]):
		roadside.populate(road)
		verge.rebuild(road)
		structures.rebuild(road,words[12])
		if course == 4:
			coast.rebuild(road)
	var n := Core.HEADER
	_bike_packets.clear()
	for i in words[20]:
		var row := words.slice(n,n+Core.BIKE)
		n += Core.BIKE
		if course == 4:
			# Project each native 24.8 lateral coordinate exactly once. The
			# rider and motorcycle occupy different sections after a crash.
			row[5] = roundi(road.project_lane(row[4],row[5]/256.)*256.)
			row[23] = roundi(road.project_lane(row[22],row[23]/256.)*256.)
		_bike_packets[row[0]] = row
		var actor: Racer = riders.get(row[0])
		var character := data[19] if row[1] else row[32]
		if actor == null or actor.police != bool(row[2]) or actor.hero != bool(row[1]) or actor.identity!=character:
			if actor:
				actor.queue_free()
			actor = Racer.new()
			add_child(actor)
			riders[row[0]] = actor
			actor.setup(row[0],bool(row[1]),bool(row[2]),character)
			actor.lights(Tour.night(road.route))
			if row[0]==Core.GHOST:
				actor.make_ghost()
		if row[1]:
			player = actor
			boosting = (row[20] & 0x20) != 0
	for index in riders:
		riders[index].visible = not arrest and _bike_packets.has(index)
	_object_packets.clear()
	for i in words[21]:
		var row := words.slice(n,n+Core.OBJECT)
		if course == 4:
			row[6] = roundi(road.project_lane(row[5],row[6]/256.)*256.)
		_object_packets.append(row)
		n += Core.OBJECT

func tick(delta: float) -> void:
	if not player or menu or data.is_empty():
		return
	var dt := minf(delta,.08)
	if data[5] and mounted:
		sky.exposure(0.,Vector3.ZERO)
		return
	clock += dt
	if road.route in [Tour.VEGAS,Tour.AEGEAN,Tour.CHONGQING,Tour.ICELAND,Tour.RIO]:
		roadside.landmarks.tick(clock)
	if data[6] == BUSTED:
		_show_arrest(dt)
		return
	_look_targets()
	for index in _bike_packets:
		var r := riders[index]
		var pkt := _bike_packets[index]
		r.visible = r.hero or (absf(pkt[5]/256.)<3400. and pkt[4]>=data[Core.HEADER+4]-1150 and pkt[4]<=road.first+(road.tiles.size()-2)*256)
		if r.visible:
			r.advance(dt,clock,road,pkt)
	_aim(dt)
	if course == 4:
		coast.tick(dt,player.frame)
	_update_objects(dt)
	mounted = true

func _show_arrest(dt: float) -> void:
	if not arrest:
		weather.hide()
		arrest = Arrest.new()
		add_child(arrest)
		sky.beam(player.frame,false)
		arrest.begin(road,_bike_packets[player.slot],data[1],player.identity)
		sky.exposure(0.,Vector3.ZERO)
		sky.camera.attributes = camera_focus
		verge.sightline(Vector3.ZERO,Vector3.ZERO,false)
		hills.position = arrest.position
		for vehicle: Node3D in traffic.values():
			vehicle.hide()
		for actor: Racer in riders.values():
			actor.hide()
	arrest.animate(dt,data[1],sky.camera)
	if course == 4:
		coast.tick(dt,arrest.transform)
	mounted = true

# Project the nearest passing rider and the starter into the rider's own
# left/right field. A glance is visual only and cannot select an attack target.
func _look_targets() -> void:
	var hero := _bike_packets[player.slot]
	var closest := 14.
	player.glance = 0.
	player.rival_offset = Vector3.ZERO
	for slot in riders:
		var actor := riders[slot]
		if actor != player:
			actor.glance = 0.
			actor.rival_offset = Vector3.ZERO
	if hero[17]:
		return
	if data[4] > 0:
		if not mounted:
			_grid_side = -1. if hero[5]>0 else 1.
		for row in _object_packets:
			if row[0] == 32 and row[2] == 10:
				var x := (row[6]-hero[5])*Road.LATERAL/256.
				var z := maxf(1.6,(row[5]-hero[4])*Road.STEP/256.)
				player.glance = clampf(atan2(x,z),-.68,.68)*smoothstep(34.,77.,data[4])
				if not mounted:
					_grid_side = signf(x)
				break
	for index in _bike_packets:
		var other := riders[index]
		if other == player or index==Core.GHOST:
			continue
		var bike := _bike_packets[index]
		if bike[17] or data[4]>0:
			continue
		var x := (bike[5]-hero[5])*Road.LATERAL/256.
		var z := (bike[4]-hero[4])*Road.STEP/256.
		if absf(x) < .42 or absf(x)>3.1 or absf(z)>3.2:
			continue
		var distance := x*x+z*z
		var strength := 1.-smoothstep(4.,14.,distance)
		other.glance = clampf(atan2(-x,maxf(.65,-z)),-.72,.72)*strength
		var rise := clampf((bike[6]-hero[6])*Road.HEIGHT/256.,-.23,.23)
		other.rival_offset = Vector3(-x,-rise,z)
		# Never redirect a punch across the bike. The native sequence owns
		# handedness even if a second opponent passes closer on the other side.
		if road.route>=0 and hero[33]>0 and hero[33]!=index+1:
			continue
		if hero[26]>=10 and hero[26]<=27 and (hero[26]%2==1)!=(x>0.):
			continue
		if distance < closest:
			closest = distance
			player.rival_offset = Vector3(x,rise,-z)
			player.glance = clampf(atan2(x,maxf(.65,z)),-.81,.81)*strength

func _aim(dt: float) -> void:
	var cam := sky.camera
	var z := player.rider_z
	var lane := player.rider_lane
	var speed := absf(player.speed)
	var fast := .78 if steady_view else smoothstep(4.,59.,speed)
	var catch := 1.-exp(-dt*12.) if mounted else 1.
	_camera_lane = lerpf(_camera_lane,lane,catch)
	_camera_roll = lerpf(_camera_roll,0. if steady_view else -player.lean*.054,1.-exp(-dt*4.5))
	_on_foot = lerpf(_on_foot,0. if player.mode==0 else 1.,1.-exp(-dt*8.))
	# Keep the tumbling body in view. Ease back out to reveal the bike
	# as the rider braces to get up and starts steering on foot.
	var down := player.mode in [1,2]
	_tumble_view = lerpf(_tumble_view,1. if down else 0.,1.-exp(-dt*5.4))
	# Move from beside the rider to the normal chase position before "1".
	# Using the original countdown keeps both views still during a pause.
	grid_view = smoothstep(58.,183.,data[4]) if not player.mode else 0.
	# Keep the near wheel in frame as the rider folds onto the tank. Swing
	# a little behind the outer shoulder and retain the long view on foot.
	var chase := (1.-grid_view)*(1.-_on_foot)
	var distance := 4.38+.55*_on_foot+.29*fast+.23*float(player.state.get("wheelie",0.))-.88*grid_view
	_distance_mix = lerpf(_distance_mix,1. if wide_view else 0.,1.-exp(-dt*6.)) if mounted else float(wide_view)
	distance += chase*(1.32*_distance_mix-.47-.33*fast)
	# Leave room beside the bike for the starter on a narrower display.
	if grid_view>0.:
		var ratio := get_viewport().get_visible_rect().size.aspect()
		distance += grid_view*clampf((16./9.)/ratio-1.,0.,.45)*2.8
	var current := road.at(z,_camera_lane)
	var head := road.at(z+256.,lane)
	var behind := road.at(z-256.,_camera_lane)
	var smooth_grade := (head.origin.y-behind.origin.y)/(Road.STEP*2.)
	_camera_pitch = lerpf(_camera_pitch,atan(smooth_grade),catch)
	var camera_height := 1.88+.23*fast+_on_foot*.76-.70*grid_view-chase*(.17+.13*fast)
	camera_height += chase*_distance_mix*.61
	var a := current.basis.get_euler().y
	var to_bike := player.frame.origin-player.body.origin
	if player.mode in [2,3] and to_bike.length_squared()>3.24:
		var bearing := atan2(-to_bike.x,-to_bike.z)
		_chase_yaw = lerp_angle(_chase_yaw,wrapf(bearing-a,-PI,PI),1.-exp(-dt*3.))
	elif player.mode!=3:
		_chase_yaw = lerp_angle(_chase_yaw,0.,1.-exp(-dt*5.5))
	_chase_yaw = wrapf(_chase_yaw,-PI,PI)
	var stable := Basis(Vector3.UP,a+_chase_yaw)*Basis(Vector3.RIGHT,_camera_pitch*cos(_chase_yaw))
	var shake := 0. if steady_view else player.hit*.07+fast*.004
	var clearance := player.body.origin.y-current.origin.y
	var center := current.origin.lerp(player.body.origin,_on_foot)
	var airborne := clearance*(1.-_on_foot)
	var lateral := (lane-_camera_lane)*Road.LATERAL*(1.-_on_foot)
	var offset := _grid_side*grid_view+chase*_camera_roll*6.0
	var tumble := _tumble_view*_on_foot
	distance -= tumble*1.31
	camera_height -= tumble*.83
	offset -= tumble*clampf(lane/200.,-.84,.84)
	cam.position = center+stable*Vector3(sin(clock*57.)*shake+1.20*offset,camera_height+cos(clock*46.)*shake,distance) + Vector3.UP*airborne*.89
	var target := center+stable*Vector3(lateral*.78+.29*offset,1.01-.22*_on_foot+.032*grid_view-.094*chase,-2.44+1.40*_on_foot+2.17*grid_view+.59*chase)+Vector3.UP*airborne*.94
	target += stable*Vector3(-.22*offset,-.41,.59)*tumble
	cam.look_at(target,Vector3.UP)
	cam.rotate_object_local(Vector3.BACK,_camera_roll)
	_camera_fov = lerpf(_camera_fov,48.+chase*_distance_mix*3.+fast*8.6+(3.5 if boosting and not steady_view else 0.),1.-exp(-dt*4.))
	cam.fov = _camera_fov
	if course in [2,3]:
		var focus := player.body.origin+Vector3.UP*lerpf(.93,.38,tumble)
		verge.sightline(cam.position,focus,player.mode!=0 or player.state.get("offroad",false))
	sky.beam(player.frame,player.mode==0)
	sky.exposure(speed if player.mode==0 else 0., -player.frame.basis.z)
	weather.update(road,cam,clock,-player.frame.basis.z*speed)
	hills.position = current.origin

# During a crash the rider may land beyond the car, or the chase camera
# may cross its roof. Test in the vehicle's own frame so cars in front and
# across the next lane remain solid.
func _sightline(car: MeshInstance3D, dt: float) -> void:
	var camera := sky.camera.position
	var fade := 0.
	if camera.distance_squared_to(car.position)<144.:
		var local := car.transform.affine_inverse()
		var origin := local*camera
		var target := player.body.origin+Vector3.UP*(1.01 if player.mode==0 else .68)
		var focus := local*target
		var hull := car.get_aabb()
		# The mesh bounds include the tyre contact patch and wing mirrors.
		hull.position.x += .17
		hull.size.x -= .34
		var hit = hull.intersects_segment(origin,focus)
		if hit!=null:
			var depth := focus.distance_to(hit)
			fade = .956*smoothstep(.15,.81,depth) if not hull.has_point(origin) else 1.
	if car.transparency>0. or fade>0.:
		car.transparency = maxf(fade,car.transparency-dt*5.)

func _update_objects(dt: float) -> void:
	var seen := {}
	for row in _object_packets:
		var distance := row[5]-player.rider_z
		if distance < -1000 or distance > 16400:
			continue
		var kind: int = row[0]
		var id := Vector2i(kind,row[1])
		var node: Node3D = traffic.get(id)
		if kind == 16:
			if node == null:
				node = roadside.catalog.make(roadside.catalog.traffic_kind(course,row[2]),row[2]+row[1])
				add_child(node)
				traffic[id] = node
			var basis: Transform3D = node.traffic_pose(road,row,dt)
			basis.origin.y += road.branch_rise(row[5],row[6]/256.)
			node.transform = basis
			node.set_traffic_state(bool(row[4]),row[9])
			_sightline(node,dt)
			seen[id] = true
		elif kind == 32:
			if absf(row[6]/256.)>2350. or distance>7950:
				continue
			if node == null:
				node = Person.new()
				add_child(node)
				traffic[id] = node
				node.setup(row[1],row[2])
			var x := row[6]/256.
			var idx := clampi((row[5]-road.first)>>8,0,road.tiles.size()-1)
			var pose := road.at(row[5],x,maxf(0.,row[7]*Road.HEIGHT/256.)+road.shoulder_height(idx,x))
			var turn := -row[3]*PI/2.
			if row[2] == 10:
				# The starter stands on different sides of each starting grid.
				# Face the incoming line, then hold that bearing as bikes pass.
				turn = PI - _grid_side*.47
			pose.basis *= Basis(Vector3.UP,turn)
			if node.position.distance_squared_to(pose.origin)<12.:
				node.transform = node.transform.interpolate_with(pose,1.-exp(-dt*30.))
			else:
				node.transform = pose
			var anim := row[10]
			if row[2] == 10 and data[4] < 65:
				anim = 6
			node.pose(dt,{"time":clock,"speed":row[9]*Racer.SPEED,"kind":row[2],"direction":row[3],
				"action":anim,"fallen":row[4]==2,"phase":clampf(row[11]/5.,0.,1.)})
			seen[id] = true
		elif kind & 0x3c0:
			if node == null:
				node = SignalHead.new()
				add_child(node)
				traffic[id] = node
			var at := road.at(row[5],row[6]/256.)
			node.position = at.origin
			node.rotation.y = at.basis.get_euler().y-row[3]*PI/2.
			node.set_light(row[4])
			seen[id] = true
	for id in traffic.keys():
		if not seen.has(id):
			traffic[id].queue_free()
			traffic.erase(id)

# Keep the menu backdrop separate from the course ring. Once a race starts
# every pose and tile is taken from the running classic engine.
var showroom_floor: Garage
var exhibition: Racer
var _model := 0
var _overview := false
var _display_bike := false
var _display_person := false
var _gesture := ""
var _view_timer := 0.
var _garage_pose := Transform3D.IDENTITY

func showroom(screen: int, choice: int, model: int, character: int, route := -1) -> void:
	var index := choice if screen in [10,27] and choice < 5 else 2
	if screen in [15,16,20,21,22,23,24,25]:
		index = 0
	elif screen==14:
		index = 3
	elif screen>=28 and not data.is_empty():
		index = data[2]
		route = data[23]
	if exhibition == null or exhibition.identity != character:
		if exhibition:
			exhibition.hide()
			exhibition.queue_free()
		exhibition = Racer.new()
		add_child(exhibition)
		exhibition.setup(0,true,false,character)
		for mesh: GeometryInstance3D in exhibition.find_children("*","GeometryInstance3D",true,false):
			mesh.layers = 2
	_model = model
	_overview = screen in [10,27]
	var last_bay := _display_bike
	_display_bike = screen in [20,21,22,23,24]
	_display_person = screen in [14,15,16,25] or screen>=28
	_gesture = {28:"lost",29:"busted",30:"win",31:"lost",32:"win"}.get(screen,"")
	exhibition.lights(Tour.night(route))
	exhibition.rider.visible = not _display_bike
	exhibition.show()
	if not menu or course != index or road.route!=route or last_bay != _display_bike:
		_select(index,route)
		if _display_bike:
			for outside in [road,roadside,structures,verge,hills]:
				outside.hide()
			if not showroom_floor:
				showroom_floor = Garage.new()
				add_child(showroom_floor)
			showroom_floor.show()
			_garage_pose = Transform3D(Basis.IDENTITY,Vector3.UP*Garage.DECK)
		else:
			_preview_route(index)
		sky.showroom(_garage_pose, index, _display_bike)
		_view_timer = 0.
	menu = true
	sky.camera.attributes = camera_focus
	preview(0.)

func _preview_route(index: int) -> void:
	# Show the actual tunnel approach in the mountain preview so its
	# materials can be prepared before the timed run.
	var offset := 0
	if index==1 and road.route>=0:
		while offset<160 and not Tour.tunnel(road.route,offset+6):
			offset += 1
	var strips := PackedInt32Array()
	strips.resize(Core.SECTIONS*Road.STRIDE)
	for i in Core.SECTIONS:
		var p := i*Road.STRIDE
		var half := 500 if index == 0 else 250
		var section := i+offset-12
		strips[p] = Road.TRACK_START+section*256
		if road.route>=0:
			strips[p+1] = Tour.bend(road.route,section*Road.STEP)
			strips[p+2] = Tour.rise(road.route,section*Road.STEP)
		else:
			strips[p+1] = int(-sin((i+6)*.075)*6.)
			strips[p+2] = int(cos((i-5)*.062)*9.)
		strips[p+5] = -half
		strips[p+6] = half
		strips[p+7] = -half-130
		strips[p+8] = half+130
		strips[p+11] = 0 if index == 0 else 1
		strips[p+18] = 1
		if index==1 and road.route>=0 and Tour.tunnel(road.route,section):
			strips[p+11] = 3
			strips[p+7] = -Tour.TUNNEL_HALF
			strips[p+8] = Tour.TUNNEL_HALF
	road.update_ring(strips,0,Core.SECTIONS,0)
	road.material.set_shader_parameter("start_z",-999.)
	roadside.populate(road)
	verge.rebuild(road)
	structures.rebuild(road,0)
	if course == 4:
		coast.rebuild(road)
	_garage_pose = road.at(Road.TRACK_START+offset*256,135.)
	hills.position = _garage_pose.origin

func preview(dt: float) -> void:
	if dt > 0. or mounted:
		sky.exposure(0.,Vector3.ZERO)
	_view_timer += dt
	if road.route in [Tour.VEGAS,Tour.AEGEAN,Tour.CHONGQING,Tour.ICELAND,Tour.RIO]:
		roadside.landmarks.tick(_view_timer)
	if course == 4:
		coast.tick(dt,_garage_pose)
	var cam := sky.camera
	var t := _view_timer
	var ang := 1.59+.69*cos(t*.187+.24) if not _overview else .76+.125*sin(t*.29)
	var space := (4.17 if not _overview else 4.72)+.065*cos(t*.35)
	# The UI expands vertically on 16:10 and 4:3 displays. Preserve the
	# horizontal angle of the 16:9 composition so neither tyre is cropped.
	var view := get_viewport().get_visible_rect().size
	var vertical := 37. if _overview else (35. if _display_person else 32.1)
	var fit := maxf(1., (16./9.)*view.y/maxf(1.,view.x))
	cam.fov = rad_to_deg(2.*atan(tan(deg_to_rad(vertical)*.5)*fit))
	if _display_bike:
		ang = 1.53+.80*sin(t*.29+.52)
		space = 4.46
	elif _display_person:
		ang = 2.11+.35*sin(t*.28)
		space = 4.84
	var side := Vector3(cos(ang),0.,-sin(ang))
	var eye := Vector3(sin(ang),0.,cos(ang))*space
	var aim := Vector3(0.,.764 if not _overview else .86,.03)
	cam.position = _garage_pose*(eye+Vector3.UP*(.908+.088*sin(t*.42)+(.31 if _overview else 0.)))
	var framing := .72 if not _overview else 1.08
	if _display_person:
		framing = 1.18
		# Leave headroom for a raised glove on the results screen.
		aim.y = .88 if _gesture in ["win","busted"] else .64
	elif _display_bike:
		framing = .85
		aim.y = .427
	cam.look_at(_garage_pose*(aim-side*framing),Vector3.UP)
	exhibition.display_pose(_garage_pose,_model,t,dt,_gesture)
	weather.update(road,cam,_view_timer,Vector3.ZERO)
