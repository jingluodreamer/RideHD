extends Node3D
## Visual state for one native racer slot. Damage, weapon choice and mounting
## remain authoritative in the simulation.
const Bike := preload("res://bike/bike.gd")
const Effects := preload("res://bike/effects.gd")
const Rider := preload("res://rider/rider.gd")
const Road := preload("res://course/road.gd")
const COLORS := ["db1828","e59517","1462ad","588434","ede5d6","cd4627","432d59","258684",
	"c33759","273c66","cba16d","14171e","8c2821","328fae","97632e","dfdfdc"]
const SPEED := .004472
const ANGLE := TAU/16777216.0
var bike := Bike.new()
var rider := Rider.new()
var effects := Effects.new()
var hero := false
var police := false
var _ghost := false
var slot := 0
var identity := -1
var z := 0.
var lane := 0.
var lean := 0.
var speed := 0.
var mount := 0
var mode := 0
var rider_z := 0.
var rider_lane := 0.
var frame := Transform3D.IDENTITY
var body := Transform3D.IDENTITY
var hit := 0.
var glance := 0.
var rival_offset := Vector3.ZERO
var state := {}
var _bike_altitude := 0.
var _rider_altitude := 0.
var _tuck := 0.
var _wheelie := 0.
var _gear := -1
var _shift_age := 1.
var _shift_dir := 0.
var _run_angle := 0.
var _pose_from := Basis.IDENTITY
var _down := 0.
var _mode_time := 0.
var _sequence := -1
var _last_cell := 0
var _phase := 0.
var _pose_dt := 0.
var _health := -1
var _was_placed := false
var _fall_side := 1.
var _attack := 0
var _backhand := false
var _take_weapon := false
var _side := 1.
var _clip_duration := 0.
var _heading := 0.
var _contact: MeshInstance3D
var _rider_contact: MeshInstance3D
static var _contact_plane: PlaneMesh

# Only private mesh builders run off the main thread. The live caches are
# populated once the complete set is returned, before the first grid is built.
static func build_field() -> Array:
	var bikes := {}
	var suits := {}
	for family in [Bike.Builder.RAT,Bike.Builder.SPORT,Bike.Builder.SUPER,Bike.Builder.PATROL]:
		for tier in [Bike.Builder.FAR,Bike.Builder.ROAD]:
			bikes[family*2+tier] = Bike.Builder.new().build(family,tier)
	for cut in [Rider.Body.Cut.CLASSIC,Rider.Body.Cut.DENIM,Rider.Body.Cut.CIRCUIT,Rider.Body.Cut.PATROL]:
		for close in [false,true]:
			suits[cut*2+int(close)] = Rider.Body.new().build(close,cut)
	return [bikes,suits]

static func install_field(meshes: Array) -> void:
	Bike._models.merge(meshes[0])
	Rider._suits.merge(meshes[1])

func setup(index: int, is_hero: bool, is_cop: bool, character: int) -> void:
	slot = index
	identity = character
	hero = is_hero
	police = is_cop
	var paint := Color("e11924") if hero and character==0 else Color(COLORS[posmod(character,16)])
	if police:
		paint = Color("e1e3dc")
	add_child(bike)
	add_child(rider)
	add_child(effects)
	effects.setup(hero)
	bike.setup(index,paint,hero,police,character)
	rider.setup(character if hero else index,paint,hero,police)
	# A soft tyre contact supplements directional shadows at the ground.
	if not _contact_plane:
		_contact_plane = PlaneMesh.new()
		_contact_plane.size = Vector2(1.05,2.88)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://course/contact.gdshader")
		_contact_plane.material = mat
	_contact = MeshInstance3D.new()
	_contact.mesh = _contact_plane
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_contact)

func lights(enabled: bool) -> void:
	bike.lights(enabled)
	var suit := rider._model.material_override as ShaderMaterial
	suit.set_shader_parameter("night",enabled)

func make_ghost() -> void:
	_ghost = true
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://ghost.gdshader")
	var models := bike._parts.duplicate()
	models.append(rider._model)
	for mesh in models:
		mesh.material_override = glass
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects.hide()

func display_pose(frame3d: Transform3D, variant: int, t: float, dt: float, gesture: String) -> void:
	bike.transform = frame3d
	rider.transform = frame3d
	_contact.transform = frame3d.translated_local(Vector3.UP*.009)
	state = {"speed":0.,"time":t,"brake":.05,"lean":0.,"mode":0,"tuck":.10,"stopped":true,"variant":variant,"gesture":gesture,"parked":true}
	bike.pose(dt,state)
	rider.pose(dt,state)

func _animation(seq: int, cell: int, dt: float, progress: int) -> void:
	# Sequences 10..27 are left/right pairs of chain, baton, punches and
	# kicks. Repeated swings can start without a change in sequence number.
	var strike := seq >= 10 and seq <= 27
	if strike and (_sequence != seq or _last_cell > cell):
		_side = 1. if seq % 2 else -1.
		_backhand = seq in [12,13,18,19,24,25]
		_take_weapon = seq in [14,15,20,21]
		if seq < 16:
			_attack = 5
		elif seq < 22:
			_attack = 4
		elif seq < 24:
			_attack = 1
		elif seq < 26:
			_attack = 2
		else:
			_attack = 3
		_clip_duration = [.0,.35,.35,.4167,.39,.53][_attack]
		_phase = 0.
	_sequence = seq
	_last_cell = cell
	if not _attack:
		return
	if strike and progress>0:
		_phase = (progress-1)*.0001
		return
	_phase += dt/_clip_duration
	if strike:
		# PLAYERINPUT restarts the first cell while holding a fist or club
		# backhand. Stay wound up until the native release or a side switch.
		if seq in [18,19,24,25] and cell == 0:
			_phase = minf(_phase,.268)
		else:
			var cells := 5. if _attack == 5 else (2. if _attack == 3 else 3.)
			_phase = maxf(_phase,cell/cells)
	elif _phase < .61:
		# An interrupted wind-up returns to the grips without landing a blow.
		_phase = 1. if _phase < .34 else .61
	if _phase >= 1.:
		_attack = 0
		_phase = 0.

# The pavement rises by a constant amount over each segment. At a crest,
# the two axles may sit on different segments. Interpolate their supports
# separately instead of steering the whole bike into the next grade early.
func _support(road: Road, section: float, x: float) -> float:
	var i := clampi(floori(section),0,road.tiles.size()-2)
	var f := clampf(section-i,0.,1.)
	return lerpf(road.center[i].y+road.shoulder_height(i,x),
		road.center[i+1].y+road.shoulder_height(i+1,x),f)

func _seat_wheels(road: Road, tile: int) -> void:
	var half := Bike.REAR_AXLE.z
	var section := (z-road.first)/256.
	# The inner line through a bend is shorter than the road centre.
	var run := Road.STEP-lane*Road.LATERAL*road.tiles[tile][1]*Road.TURN
	var forward := Vector3(sin(road.angle[tile]),0.,-cos(road.angle[tile]))
	var dz := half*forward.dot(-frame.basis.z)/maxf(2.,run)
	var dx := half*sin(_heading)/Road.LATERAL
	var front := _support(road,section+dz,lane+dx)
	var rear := _support(road,section-dz,lane-dx)
	var pitch := atan2((front-rear)/(2.*half)+frame.basis.z.y,frame.basis.y.y)
	var weight := 1.-smoothstep(.0,.24,_bike_altitude)
	frame.origin.y += weight*clampf((front+rear)*.5-frame.origin.y,-.17,.17)
	frame.basis *= Basis(Vector3.RIGHT,weight*clampf(pitch,-.31,.31))

func advance(delta: float, clock: float, road: Road, src: PackedInt32Array) -> void:
	var dt := minf(.10,delta)
	var teleport := not _was_placed or absf(z-src[4]) > 1600.
	var blend := 1. if teleport else 1.-exp(-dt*39.)
	_was_placed = true
	var next_mode := 0
	mount = src[17]
	if mount == 1:
		next_mode = 1
	elif mount == 2:
		next_mode = 3 if src[26] in [37,38] else 2
	elif mount == 3:
		next_mode = 4
	if next_mode != mode:
		_pose_from = body.basis.orthonormalized()
		if next_mode == 1:
			_fall_side = signf(lean) if absf(lean)>.04 else (-1. if src[34] < 0 else 1.)
		_mode_time = 0.
		mode = next_mode
	_mode_time += dt
	# The simulator halves physical lean at low speeds and adds more at
	# speed. Keep a little steering anticipation between quantized angles.
	var effort := clampf(float(src[8])/maxi(1,src[9]),-1.,1.)
	var bank := clampf(src[10]*ANGLE/.76,-1.,1.)
	var target_lean := lerpf(bank,effort,.28) if not mount else effort
	# The standalone simulation already filters bank at 60 Hz.
	lean = target_lean if road.route>=0 and not mount else lerpf(lean,target_lean,1.-exp(-dt*14.))
	speed = src[7]*SPEED
	if _gear!=src[15]:
		if _gear>=0 and not teleport and speed>2. and not mount:
			_shift_age = 0.
			_shift_dir = signf(src[15]-_gear)
		_gear = src[15]
	_shift_age += dt
	var shift := sin(PI*clampf(_shift_age/.233,0.,1.))*_shift_dir if not mount else 0.
	var braking := clampf(float(src[13])/mini(-1,src[14]),0.,1.)
	var goal := maxf(.08,smoothstep(5.,39.,speed)*.83) if not mode else 0.
	_tuck = lerpf(_tuck,goal,1.-exp(-dt*5.))
	hit = maxf(0.,hit-dt*2.9)
	if _health >= 0 and src[30] < _health:
		hit = 1.
	_health = src[30]
	# Core samples the same fixed-step interval for bikes and traffic.
	# Smoothing a position again adds speed-dependent collision error.
	z = src[4]
	lane = src[5]/256.
	rider_z = src[22] if mount else z
	rider_lane = src[23]/256. if mount else lane
	# nRise is clearance above the *native* terrain. It can jump by tens of
	# metres at a cliff. Combine both terms before projecting onto this road.
	var lift := maxf(0.,src[6]/256.+minf(0.,src[12]))*Road.HEIGHT
	var rider_lift := maxf(0.,src[24]/256.+minf(0.,src[36]))*Road.HEIGHT
	_bike_altitude = lerpf(_bike_altitude,lift,blend)
	_rider_altitude = lerpf(_rider_altitude,rider_lift,blend)
	var tile := clampi(floori((z-road.first)/256.),0,road.tiles.size()-1)
	var offroad := (lane < road.edge(tile,-1) or lane > road.edge(tile,1)) and road.branch_rise(z,lane) == 0.
	var shoulder := road.shoulder_height(tile,lane)
	frame = road.at(z,lane,shoulder)
	var course_heading := src[11]*ANGLE
	if not mount:
		course_heading = clampf(course_heading,-.52,.52)
	_heading = lerp_angle(_heading,course_heading,1.-exp(-dt*18.))
	frame.basis = frame.basis.rotated(frame.basis.y,-_heading)
	if not mount and _bike_altitude < .24:
		_seat_wheels(road,tile)
	var roll_target := 1. if mount in [1,2] else 0.
	_down = move_toward(_down,roll_target,dt*(1.45 if mode == 4 else 2.5))
	var roll := lerpf(-lean*.76,-_fall_side*1.43,_down)
	var bike_frame := frame.translated_local(Vector3.UP*(_bike_altitude+_down*.245+(1.-_down)*.027*lean*lean))
	bike_frame.basis *= Basis(Vector3.BACK,roll)
	_wheelie = lerpf(_wheelie,1. if not mount and src[26]==4 else 0.,1.-exp(-dt*7.5))
	if _wheelie>.001:
		var pivot := Vector3(0,0,.715)
		var rotation := Basis(Vector3.RIGHT,_wheelie*.195)
		bike_frame *= Transform3D(rotation,pivot-rotation*pivot)
	if not mount and _bike_altitude > .035:
		bike_frame.basis *= Basis(Vector3.RIGHT,clampf(src[39]*.00007,-.33,.33)*smoothstep(.035,.24,_bike_altitude))
	bike.transform = bike_frame
	_contact.visible = not _ghost and _bike_altitude < .45
	if _contact.visible:
		_contact.transform = frame.translated_local(Vector3.UP*.025)
	_animation(src[26],src[27],dt,src[28] if road.route>=0 else 0)
	# Look through the bend ahead, leading the steering and the lean.
	var ahead := mini(tile+3+int(absf(speed)*.11),road.angle.size()-1)
	var curve := clampf(road.angle[ahead]-road.angle[tile],-.38,.38)
	var look := glance if absf(glance) > .02 else curve*smoothstep(2.,18.,absf(speed))
	var ground_up := frame.basis.y
	if mode:
		_attack = 0
		_side = _fall_side
		_phase = clampf(_mode_time / (.8 if mode == 1 else .72),0.,1.)
		var spread := .48
		if mode==3:
			spread = lerpf(.48,.22,smoothstep(.21,.55,_mode_time))
		body = road.footing(rider_z,rider_lane,spread)
		ground_up = body.basis.y
		body.origin += Vector3.UP*_rider_altitude
		if mode == 3:
			var difference := frame.origin-body.origin
			var desired := body.basis.get_euler().y - src[35]*ANGLE
			if (src[26] == 37 or absi(src[38])<100) and difference.length_squared() > .004:
				desired = atan2(-difference.x,-difference.z)
			if _mode_time <= dt:
				_run_angle = desired
			_run_angle = lerp_angle(_run_angle,desired,1.-exp(-dt*14.))
			body.basis = Basis(Vector3.UP,_run_angle)
		elif mode == 4:
			body = body.interpolate_with(bike_frame,smoothstep(.04,.88,_phase))
		if mode in [3,4] and _mode_time<.26:
			body.basis = _pose_from.slerp(body.basis.orthonormalized(),smoothstep(.0,.26,_mode_time))
	else:
		body = bike_frame
	rider.transform = body
	state = {"variant":src[3],"speed":speed,"time":clock,"brake":braking,"lean":lean,
		"mode":mode,"look":look,"phase":_phase,"side":_side,"attack":_attack,"hit":hit,"tuck":_tuck,
		"rival":rival_offset, "backhand":_backhand,"take_weapon":_take_weapon,"gesture":{5:"win",6:"one_arm",9:"hit"}.get(src[26],""),
		"wheelie":_wheelie,"shift":shift,"rpm":clampf(src[16]/65535.,0.,1.),"stopped":src[26]==8 and speed<1.,"waiting":src[26]==37,
		"run_speed":absf(src[38]*SPEED),
		"rail":src[25],"grounded":_bike_altitude<.07,"skid":clampf(absf(src[21])/75.,0.,1.),"offroad":offroad}
	if mode:
		state["rider_sequence"] = src[26]
		state["rider_altitude"] = _rider_altitude
		state["ground_up"] = body.basis.inverse()*ground_up
		state["bike_to_rider"] = body.affine_inverse()*bike_frame
	bike.pose(dt,state)
	# Move every bike each frame. At a distance only the skeleton can wait.
	_pose_dt += dt
	var distance := absf(z-road.tiles[12][0])*Road.STEP/256.
	var cadence := 1./15. if distance>82. else 1./30.
	if hero or teleport or mode or mount or _attack or distance<36. or _pose_dt+.00001>=cadence:
		rider.pose(_pose_dt,state)
		_pose_dt = 0.
	if mode in [1,2,3] or _rider_contact:
		_contact_shadow()
	if not _ghost:
		effects.transform = frame
		effects.pose(dt,state)

func _contact_shadow() -> void:
	var falling := mode in [1,2,3] and _rider_altitude<.68
	if not _rider_contact and falling:
		_rider_contact = MeshInstance3D.new()
		_rider_contact.mesh = _contact_plane
		_rider_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_rider_contact)
	if not _rider_contact:
		return
	_rider_contact.visible = falling
	if not falling:
		return
	var rig := rider._rig
	var torso := rig.get_bone_pose(Rider.Body.CHEST)
	var shoulder := torso*Vector3(0.,.481,0.)
	var pose := body*rig.transform
	var lift := rig.position.dot(rider._floor_up)
	pose.origin -= Vector3.UP*_rider_altitude
	pose.origin += pose.basis.y*(.019-lift)
	_rider_contact.transform = pose
	_rider_contact.set_instance_shader_parameter(&"torso",Vector4(shoulder.x,shoulder.z,torso.origin.x,torso.origin.z))
	_rider_contact.set_instance_shader_parameter(&"clearance",maxf(0.,lift+_rider_altitude+.5*(shoulder.y+torso.origin.y)))
