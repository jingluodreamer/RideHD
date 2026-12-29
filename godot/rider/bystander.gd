extends "human_rig.gd"
## Native hazard actors. Their world positions, headings and impact state remain
## owned by the race simulation. Each person faces local -Z.

const StreetMesh = preload("street_mesh.gd")
const Clothes = preload("street.gdshader")
const FlagCloth = preload("flag.gdshader")
const STARTER := 10
const SKINS := ["cd9475", "a56d4b", "d4a080", "714531", "b9825a", "ddaa80"]
const HAIR := ["372017", "21171a", "49332b", "211719", "6b4933", "88532b"]
const SHIRTS := ["e7a521", "2d7a91", "ae3422", "277553", "4d5489", "e0d4bd", "aa544c"]
const JEANS := ["373d48", "425d73", "322e37", "6d6351", "252538"]
const TRIM := ["29303e", "892823", "d9d0b8", "362944", "d7ccbc"]
enum Action { WALK, IDLE, GESTURE, FALL, SWAT, RUN, FLAG }

static var _meshes := {}
var _clothes := ShaderMaterial.new()
var _index := 0
var _kind := -1
var _look := 0
var _near := false
var _action := -1
var _step := 0.
var _elapsed := 0.
var _pending := 0.
var _clock := 0.
var _flag_swing := 0.
var _foot_origin := Vector3.ZERO
var _gait := 0.
var _open := .73
var _drop := 0.
var _pole: Node3D
var _fabric: ShaderMaterial


func setup(index: int, kind: int) -> void:
	_index = index
	_kind = kind
	_look = StreetMesh.Look.STARTER if kind == STARTER else posmod(index + kind, 4)
	_near = kind == STARTER
	_action = -1
	_step = index * 1.72
	_pending = 0.
	_clock = 0.
	_flag_swing = 0.
	_foot_origin = position
	_gait = 0.
	_open = .73
	_install(_mesh(_near))
	var height := .98 + .025 * posmod(index, 6)
	var width := .91 + .05 * posmod(index * 7, 5)
	if kind == 5:
		width += .14
	elif kind == 7:
		width -= .07
	_rig.scale = Vector3(width, height, 1.)
	_clothes.shader = Clothes
	var complexion := posmod(index * 5 + kind, SKINS.size())
	var top := Color(SHIRTS[posmod(index * 3, SHIRTS.size())])
	var trim := Color(TRIM[posmod(index, TRIM.size())])
	var pants := Color(JEANS[posmod(index * 2, JEANS.size())])
	if _look == StreetMesh.Look.DENIM:
		top = Color("456891")
	elif _look == StreetMesh.Look.STARTER:
		top = Color("eb590e")
		trim = Color("16263d")
		pants = Color("2a323d")
		_make_flag()
	_clothes.set_shader_parameter("look", _look)
	_clothes.set_shader_parameter("top", top)
	_clothes.set_shader_parameter("pants", pants)
	_clothes.set_shader_parameter("trim", trim)
	_clothes.set_shader_parameter("skin", Color(SKINS[complexion]))
	_clothes.set_shader_parameter("hair", Color(HAIR[complexion]))
	_model.material_override = _clothes
	pose(0., {"action": Action.IDLE})


func _mesh(close: bool) -> ArrayMesh:
	var key := 2 * _look + int(close)
	if not _meshes.has(key):
		_meshes[key] = StreetMesh.new(_look).build(close)
	return _meshes[key]


func _make_flag() -> void:
	if _pole:
		return
	_pole = Node3D.new()
	_rig.add_child(_pole)
	var handle := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.height = .99
	shaft.top_radius = .011
	shaft.bottom_radius = .014
	shaft.radial_segments = 14
	shaft.rings = 1
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("979b9f")
	metal.roughness = .31
	metal.metallic = .73
	shaft.material = metal
	handle.mesh = shaft
	handle.position.y = .34
	_pole.add_child(handle)
	var flag := MeshInstance3D.new()
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(.73, .49)
	cloth.subdivide_width = 30
	cloth.subdivide_depth = 11
	_fabric = ShaderMaterial.new()
	_fabric.shader = FlagCloth
	cloth.material = _fabric
	flag.mesh = cloth
	flag.position = Vector3(.37, .561, 0.)
	flag.extra_cull_margin = .25
	_pole.add_child(flag)


func pose(delta: float, state: Dictionary) -> void:
	var kind := int(state.get("kind", _kind))
	if kind != _kind:
		setup(_index, kind)
	var action := int(state.get("action", Action.IDLE))
	# The native animation can still be 0xff while a new pedestrian crosses.
	var speed := absf(float(state.get("speed", 0.)))
	if action in [255, Action.IDLE] and kind in [5, 6, 7] and speed > .1:
		action = Action.RUN if speed > 2.7 else Action.WALK
	if bool(state.get("fallen", false)):
		action = Action.FALL
	var changed := action != _action
	if changed:
		_drop = 0.
		_elapsed = 0.
		_action = action
	_clock += delta
	_elapsed += delta
	_pending += delta
	# Far pedestrians still track their native positions every frame. Only the
	# skeleton update is decimated, and state changes are applied immediately.
	if is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera:
			var d2 := global_position.distance_squared_to(camera.global_position)
			var near := d2 < (625. if _near else 441.)
			if near != _near:
				_near = near
				_model.mesh = _mesh(near)
			if not changed and d2 > 1600. and _pending < (.111 if d2 > 5625. else .055):
				return
	var dt := _pending
	_pending = 0.
	var t := float(state.get("time", _clock)) + _index * 2.14
	var phase := clampf(state.get("phase", 0.), 0., 1.)
	var is_starter := kind == STARTER or action == Action.FLAG
	if _near and not is_starter:
		var eyelid := absf(fposmod(t + .63 * _index, 4.27) - 2.05)
		_clothes.set_shader_parameter("blink", smoothstep(.014, .112, eyelid))
		_clothes.set_shader_parameter("gaze", .00183 * sin(1.12 * t + sin(1.84 * t)))
		var spread := .73
		match action:
			Action.GESTURE, Action.FALL:
				spread = 1.
			Action.RUN, Action.SWAT:
				spread = .08
			Action.WALK:
				spread = .54
		_open = move_toward(_open, spread, dt * 7.5)
		if _model.get_blend_shape_value(0) != _open:
			_model.set_blend_shape_value(0, _open)
	if is_starter and not _pole:
		_make_flag()
	if _pole:
		_pole.visible = is_starter and action != Action.FALL
	if action == Action.FALL:
		_drop = move_toward(_drop, maxf(phase, clampf(_elapsed / .54, 0., 1.)), dt * 2.46)
		_fall(_drop)
		return
	var walking := action == Action.WALK or action == Action.RUN
	var running := action == Action.RUN
	var direction := float(state.get("direction", 1))
	var side := -1. if direction < 0. or direction == 3. else 1.
	# Ground contact advances with actual road travel. This also covers
	# irregular simulation deliveries and the lower update rate at distance.
	var travelled := absf((position - _foot_origin).dot(basis.z))
	_foot_origin = position
	var cycle := 1.86 if running else 1.14
	_gait = move_toward(_gait, 1. if walking else 0., dt * 8.)
	if walking:
		if travelled > 1.1:
			# A reused traffic slot may begin far from its previous position.
			travelled = 0.
		_step = fposmod(_step + TAU * travelled / cycle, TAU)
	var stride := sin(_step) * _gait
	var bob := lerpf(.006 * sin(t * 2.45), cos(_step * 2.) * (-.035 if running else .024), _gait)
	# Native swats have just two frames. Time the wind-up and extension between them.
	var swat := clampf(_elapsed / .38, 0., 1.)
	if phase > 0. and phase < 1.:
		swat = lerpf(swat, phase, .63)
	var wind := _window(swat, 0., .23, .3, .53) if action == Action.SWAT else 0.
	var hit := _window(swat, .23, .46, .57, .96) if action == Action.SWAT else 0.
	var wave := sin(t * 8.36) if action == Action.GESTURE else 0.
	# A flag sweep eases in as the countdown finishes. Native frame 5 loops
	# back to 0, so the fabric and arm must not use that index as an angle.
	var sweep := sin(t * 5.35) if action == Action.FLAG else 0.
	_flag_swing = lerpf(_flag_swing, sweep, 1. - exp(-dt * 22.))
	var flag_swing := _flag_swing if is_starter else 0.
	# A bent wrist checks the lift at shoulder height. Keep the downstroke
	# long and let the cloth continue past the hand at the top of the arc.
	if flag_swing < 0.:
		flag_swing /= 1.-1.16 * flag_swing
	var base_y := lerpf(.868, .839 if running else .859, _gait)
	var shift := sin(t * 1.42) * .018 if walking else cos(t * .91) * .024
	var hip := Vector3(.026 * stride + shift + .029 * flag_swing, base_y + bob - .012 * absf(flag_swing), 0.)
	var pelvis := Basis.from_euler(Vector3(-.055, .126 * stride + flag_swing * .092, .046 * stride - shift * .85))
	var shoulder_turn := -.196 * stride + .32 * side * (hit - wind) - .23 * flag_swing
	var tilt := -.062 - (.155 if running else .037) * _gait - .09 * hit
	var rotation := Basis.from_euler(Vector3(tilt, shoulder_turn, -.07 * stride + .043 * wave - .083 * flag_swing + shift))
	var head := Basis.from_euler(Vector3(-.058 + .026 * sin(t * 3.1),
			.21 * sin(t * 1.17) - .075 * stride, .042 * sin(t * 1.42)))
	_joint(Body.HIPS, hip, pelvis)
	_joint(Body.CHEST, hip, rotation)
	_joint(Body.HEAD, hip + rotation * Vector3(0, .55, -.018) + head * Vector3(0, .104, -.017), head)
	for bone in [Body.LEFT, Body.RIGHT]:
		var s := -1. if bone == Body.LEFT else 1.
		var mirror := Vector3(s, 1., 1.)
		var advance := stride * s
		var foot := Vector3((.199 if is_starter else .145) * s, .076, .084 * s)
		var toe := 0.
		if _gait > 0.:
			var f := fposmod(_step / TAU - .25 + (.5 if s < 0. else 0.), 1.)
			var stance := .323 if running else .521
			var swing := maxf(0., (f - stance) / (1. - stance))
			var lift := sin(PI * swing)
			var reach := .5 * cycle * stance
			var z := cycle * f - reach
			if f > stance:
				z = reach * (1. - 2. * smoothstep(.0, 1., swing)) + lift * (.153 if running else .046)
			var rise := lift * (.345 - .225 * swing if running else .155 - .071 * swing)
			foot = foot.lerp(Vector3(.094 * s, .076 + rise, z), _gait)
			toe = -lift * (1.-swing) * (1.28 if running else .59) * _gait
		var sole := Basis.from_euler(Vector3(toe, -.119 * s, 0.))
		_limb(bone, false, hip + pelvis * (Body.HIP * mirror), foot, Vector3(.1 * s, 0., -1.), sole)
		var shoulder_local := Body.SHOULDER * mirror
		var slim := _look == StreetMesh.Look.RUNNER or _look == StreetMesh.Look.JACKET
		shoulder_local.x -= (.021 if slim else .008) * s
		shoulder_local.y -= .021
		if is_starter and s > 0.:
			shoulder_local.y += .019 - .029 * flag_swing
		var shoulder := hip + rotation * shoulder_local
		var wrist := shoulder + Vector3(.057 * s, -.548 + .047 * advance * advance, .194 * advance - .046)
		if not walking:
			wrist += Vector3(.011 * s * sin(t * 1.51), .009 * cos(t * 1.74 + s), .014 * sin(t * 1.38 + s))
		var pole := Vector3(.3 * s, -.06, .94)
		var hand := Basis.from_euler(Vector3(.12 - .38 * advance, -.94 * s, .05 * s))
		if running:
			wrist = shoulder + Vector3((.036 + .079 * advance) * s, -.257 - .196 * advance, -.153 + .25 * advance)
			pole = Vector3(.15 * s, -.49, .78)
			hand = Basis(Vector3.FORWARD, 1.27 * s) * Basis(Vector3.RIGHT, 1.42 - .36 * advance)
		elif action == Action.GESTURE and side == s:
			wrist = shoulder + Vector3(s * (.247 + .159 * wave), .428 - .08 * wave * wave, -.197)
			pole = Vector3(.64 * s, -.56, .03)
			hand = Basis(Vector3.BACK, s * (2.9 - .49 * wave))
		elif action == Action.SWAT and side == s:
			var chamber := shoulder + Vector3(s * .238, .13, -.154)
			var jab := shoulder + Vector3(-s * .067, .042, -.566)
			wrist = wrist.lerp(chamber, wind).lerp(jab, hit)
			hand = hand.slerp(Basis(Vector3.RIGHT, 1.47), maxf(wind, hit))
			pole = Vector3(.82 * s, -.66, .13)
		elif is_starter:
			if s > 0.:
				wrist = shoulder + Vector3(.284 + .095 * flag_swing, .112 - .218 * flag_swing, -.292)
				hand = Basis.from_euler(Vector3(1.7, -.54, .33))
				pole = Vector3(1., .07, .95)
			else:
				wrist = hip + Vector3(-.172, .133, -.084)
				hand = Basis.from_euler(Vector3(.19, .82, .08))
				pole = Vector3(-.92, .02, .36)
		_limb(bone, true, shoulder, wrist, pole, hand)
		if is_starter and s > 0.:
			var shaft := Basis.from_euler(Vector3(.065, -.083, -.315 - .865 * flag_swing))
			var joint := _rig.get_bone_pose(bone + Body.HAND)
			# Seat the staff across the curled fingers. Keep the wrist attached
			# to the forearm throughout the arc, including either reversal.
			var axis := -shaft.y
			var palm_up := _rig.get_bone_pose(bone + Body.FOREARM).basis.y.slide(axis).normalized()
			joint.basis = Basis(axis, palm_up, axis.cross(palm_up))
			_rig.set_bone_pose(bone + Body.HAND, joint)
			_pole.transform = Transform3D(shaft, joint * StreetMesh.FLAG_CENTER)
			_fabric.set_shader_parameter("clock_time", t)
			_fabric.set_shader_parameter("swing", flag_swing)


func _fall(phase: float) -> void:
	var p := smoothstep(.0, 1., phase)
	var curl := sin(phase * PI)
	# Match the jacket depth at rest, including the starter's radio.
	var floor_y := .168 if _kind == STARTER else .142
	var hip := Vector3(0., lerpf(.87, floor_y, p), .17 * curl)
	var pelvis := Basis(Vector3.RIGHT, -p * 1.57)
	var back := pelvis * Basis(Vector3.RIGHT, -.16 * curl)
	_joint(Body.HIPS, hip, pelvis)
	_joint(Body.CHEST, hip, back)
	var cap := _look == StreetMesh.Look.STARTER or _look == StreetMesh.Look.DENIM
	var tuck := .007 if cap else -.024
	_joint(Body.HEAD, hip + back * Vector3(0, .643, -.007 + p * tuck), back * Basis(Vector3.UP, p * 1.15))
	for bone in [Body.LEFT, Body.RIGHT]:
		var s := -1. if bone == Body.LEFT else 1.
		var mirror := Vector3(s, 1., 1.)
		var shoulder := hip + back * (Body.SHOULDER * mirror)
		var hand := shoulder + Vector3(s * (.08 + .216 * p), lerpf(-.53, .032 - shoulder.y, p),
				-(.273 + .073 * s) * p - .216 * curl)
		hand.y = maxf(hand.y, .032 + .06 * curl)
		var brace := Vector3(s * (.76 + .22 * p), -.48 + .61 * p, .37 + .41 * p)
		var palm := Basis(Vector3.RIGHT, 1.53 * p) * Basis(Vector3.BACK, -.135 * s * p)
		_limb(bone, true, shoulder, hand, brace, palm)
		# Roll over the toe box without pushing it through the road.
		var angle := p * 2.87
		var ankle := maxf(.077, .205 * sin(angle) + (.073 if angle < PI * .5 else .031) * cos(angle))
		var foot := Vector3(.15 * s, ankle + (.007 if s > 0. else .086) * curl, (.745 + .036 * s) * p)
		var knee := pelvis * Vector3(s * (.14 + 4.42 * p), 0, -1.)
		_limb(bone, false, hip + pelvis * (Body.HIP * mirror), foot, knee, Basis(Vector3.RIGHT, -angle))

