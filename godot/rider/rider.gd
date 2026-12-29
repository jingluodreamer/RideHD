extends "human_rig.gd"
## A shared, single-surface skin. All joint positions are solved in bike space.
## +X is rider right. The grips and pegs are fixed while the rider shifts weight.

const Outfit = preload("leathers.gdshader")
const GRIP := Vector3(.342, .96, -.43)
const PEG := Vector3(.24, .36, .20)
const SOLE := Vector3(0, -.08, -.065)
const Gear = preload("combat_gear.gd")
const Motorcycles = preload("res://bike/models.gd")
# The menu order follows CharacterToRacerIndex in RACEFADE.C. The native
# heights and weights in OPPONENTDATA.H guide silhouette and upper-body fit.
const CAREER_CUTS := [Body.Cut.HERO, Body.Cut.CLASSIC, Body.Cut.CIRCUIT, Body.Cut.CIRCUIT,
		Body.Cut.DENIM, Body.Cut.DENIM, Body.Cut.HERO, Body.Cut.CLASSIC, Body.Cut.HERO]
const CAREER_FIT := [Vector3.ONE, Vector3(1.02, 1.035, 1.036), Vector3(1.13, 1.082, 1.146),
		Vector3(.874, .899, .863), Vector3(1.086, 1.063, 1.108), Vector3(.918, .956, .918),
		Vector3(.991, .862, 1.04), Vector3(.953, 1.055, .936), Vector3(1.096, 1.063, 1.101)]

static var _suits := {}
var _cut := Body.Cut.HERO
var _character := 0
var _fit := Vector3.ONE
var _shoulder := Body.SHOULDER

var _hero := false
var _index := 0
var _mode := -1
var _elapsed := 0.0
var _close := true
var _gear: Gear
var _backhand := false
var _take_weapon := false
var _seat := Transform3D.IDENTITY
var _steer := Transform3D.IDENTITY
var _stand := 0.
var _wheelie := 0.
var _run_cycle := 0.
var _get_up := false
var _step_speed := 0.
var _fall_age := 0.
var _turns := 0.
var _settle_turn := -1.
var _spin_weight := 0.
var _hip_height := .90
var _falling_side := 1.
var _entry_pose: Array[Transform3D] = []
var _mounted_basis := Basis.IDENTITY
var _mounted_speed := 0.
var _mount_from: Array[Transform3D] = []
var _last_swing := -1
var _last_phase := 0.
var _follow_through := false
var _return_limb := -1
var _return_time := 1.
var _return_pose := Transform3D.IDENTITY
var _return_hip := Transform3D.IDENTITY
var _return_pole := Vector3.ZERO
var _return_chest := Basis.IDENTITY
var _return_head := Basis.IDENTITY
var _floor_up := Vector3.UP
var _floor_height := 0.
var _mount_model := 0
var _gesture := &""
var _previous := &""
var _gesture_side := 1.
var _gesture_age := 0.
var _gesture_mix := 0.
var _reaction := 1.
var _impact := 0.
var _impact_side := 1.
var _look := 0.
var _nod := 0.
var _shift := 0.
var _gear_change := 0.
var _line := Vector3.ZERO
var _commit := 0.


func setup(index: int, paint: Color, hero: bool, police: bool) -> void:
	_index = index
	_hero = hero
	_gesture = &""
	_previous = &""
	_gesture_age = 0.
	_gesture_mix = 0.
	_reaction = 1.
	_impact = 0.
	_last_swing = -1
	_return_limb = -1
	_character = index if hero and not police and index > 0 and index < CAREER_CUTS.size() else 0
	_cut = Body.Cut.PATROL if police else (CAREER_CUTS[_character] if hero else 1 + posmod(index, 3))
	_fit = CAREER_FIT[_character] if _character else Body.FIT[_cut]
	_shoulder = Body.SHOULDER * _fit
	_close = hero
	_install(_suit_mesh(_close))
	var suit := ShaderMaterial.new()
	suit.shader = Outfit
	suit.set_shader_parameter("paint", Color("164988") if police else paint)
	suit.set_shader_parameter("style", _cut)
	suit.set_shader_parameter("character", _character)
	_model.material_override = suit
	pose(0.0, {})


func _suit_mesh(close: bool) -> ArrayMesh:
	var key := 2 * (_cut if not _character else _character + Body.FIT.size()) + int(close)
	if not _suits.has(key):
		_suits[key] = Body.new().build(close, _cut, _fit)
	return _suits[key]


# At the limits of a lean or strike, turn the shoulders around the hip so that
# the supporting hand can still reach its grip without stretching the arm.
func _anchor(hip: Vector3, chest: Basis, side: float) -> Basis:
	var mirror := Vector3(side, 1, 1)
	var shoulder := chest * (_shoulder * mirror)
	var grip := _steer * (GRIP * mirror) - hip
	var reach := Body.UPPER_ARM + Body.LOWER_ARM + FIST.length() - .013
	if shoulder.distance_squared_to(grip) <= reach * reach:
		return chest
	var cosine := (shoulder.length_squared() + grip.length_squared() - reach * reach) / (
			2. * shoulder.length() * grip.length())
	var difference := shoulder.angle_to(grip) - acos(clampf(cosine, -1., 1.))
	return Basis(shoulder.cross(grip).normalized(), difference) * chest


func pose(delta: float, state: Dictionary) -> void:
	if not _hero and is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera:
			var d2 := camera.global_position.distance_squared_to(global_position)
			# Keep the folded leather and articulated gloves on passing
			# riders. Farther up the field the same rig needs only the suit.
			var near := d2 < (121. if _close else 81.)
			if near != _close:
				_close = near
				_model.mesh = _suit_mesh(near)
	var mode := int(state.get("mode", 0))
	if mode != _mode:
		_get_up = mode == 3 and (_mode == 1 or _mode == 2)
		if mode in [1, 2] and _mode not in [1, 2]:
			_fall_age = 0.
			_turns = 0.
			_spin_weight = 0.
			_hip_height = .90
			var launch_speed := maxf(absf(state.get("run_speed", 0.)), absf(state.get("speed", 0.)))
			# A hard stop can jump from MOUNTED directly to FALLEN and
			# zero both velocities in a single tick. Keep the approach speed.
			if _mode == 0:
				launch_speed = maxf(launch_speed, _mounted_speed)
			_settle_turn = -1. if launch_speed > 6. and (mode == 1 or _mode == 0) else 0.
			_falling_side = signf(state.get("side", 1.))
			_entry_pose.clear()
			if _mode == 0:
				var initial := Transform3D(basis.inverse() * _mounted_basis, Vector3.ZERO)
				for bone in Body.BONES:
					_entry_pose.append(initial * _rig.get_bone_pose(bone))
		_mount_from.clear()
		if mode == 4 and _mode in [2, 3]:
			for bone in Body.BONES:
				_mount_from.append(_rig.transform * _rig.get_bone_pose(bone))
		if mode == 3:
			_run_cycle = 0.
			_step_speed = 0.
		_mode = mode
		_elapsed = 0.0
	_elapsed += delta
	var t := float(state.get("time", _elapsed)) + _index * .784
	var attack := int(state.get("attack", 0)) if mode == 0 else 0
	var s := 1.0 if float(state.get("side", 1)) > 0.0 else -1.0
	# Follow the opponent in bike space. The limb solver retains the physical
	# reach of each arm and leg. This never feeds back into combat detection.
	var rival: Vector3 = state.get("rival",Vector3.ZERO)
	if rival.x != 0. and not attack and state.get("gesture","")=="hit":
		s = signf(rival.x)
	var phase := clampf(state.get("phase", _elapsed / .82), 0., 1.)
	# Stop tracking during recovery, so a passing bike cannot pull the
	# extended limb backwards after contact.
	var follow := 1. - (smoothstep(.49, .71, phase) if attack == 3 else smoothstep(.74, .855, phase))
	if _line.x * s < 0. or not attack:
		_commit = 0.
	var proximity := 0.
	if attack and rival.x * s > .21:
		proximity = (1.-smoothstep(1.41,2.27,absf(rival.z)))*(1.-smoothstep(1.85,2.52,absf(rival.x)))
		var rate := 1. if _commit < .03 else follow * (1. - exp(-delta * 26.))
		_line = _line.lerp(rival, rate)
	_commit = lerpf(_commit, proximity, follow * (1. - exp(-delta * 19.)))
	_backhand = attack > 0 and bool(state.get("backhand", attack == 2))
	_take_weapon = attack > 0 and bool(state.get("take_weapon", false))
	phase = _retract(delta, attack, s, phase)
	_update_gesture(delta, StringName(state.get("gesture", "")), s, attack, phase)
	var on_stand := mode == 0 and bool(state.get("stopped", false)) and not attack
	_stand = move_toward(_stand, 1. if on_stand else 0., delta * (4. if on_stand else 5.))
	_wheelie = clampf(state.get("wheelie", 0.), 0., 1.) if mode == 0 else 0.
	if _gear and attack < 4:
		_gear.hide_gear()
	var bike_in_rider: Transform3D = state.get("bike_to_rider", Transform3D.IDENTITY)
	var clearance := float(state.get("rider_altitude", 0.))
	var previous := _rig.position
	_rig.transform = Transform3D.IDENTITY
	_floor_up = state.get("ground_up", Vector3.UP)
	if mode in [1, 2, 3]:
		_rig.basis = Basis(Quaternion(Vector3.UP, _floor_up))
		var velocity := absf(float(state.get("run_speed", 0.)))
		var grounded := 1.
		if mode != 3:
			_fall_age += delta
			grounded = smoothstep(.05, .36, _fall_age) * (1. - smoothstep(.12, .68, clearance))
			_fall(delta, velocity, clearance, int(state.get("rider_sequence", 0)))
		else:
			_run(delta, t, velocity, bool(state.get("waiting", false)))
		# Keep the feet moving continuously as the rider approaches the
		# fallen motorcycle, even when its native position changes in steps.
		var avoid := _clear_bike(bike_in_rider).slide(_floor_up) * grounded
		_rig.position = previous.slide(_floor_up).move_toward(avoid, delta * 3.2)
		if mode != 3 or _get_up and _elapsed < .55:
			_place_on_road(clearance, delta)
		return
	var mount := 0.0
	_seat = bike_in_rider * Transform3D(state.get("seat_frame", Transform3D.IDENTITY))
	_steer = bike_in_rider * Transform3D(state.get("steering_frame", Transform3D.IDENTITY))
	if mode == 4:
		mount = 1.0 - phase
		_mount_model = Motorcycles.COP if _cut == Body.Cut.PATROL else clampi(int(state.get("variant", 0)), 0, Motorcycles.AGGRESSORE)
		var tilt := acos(clampf(bike_in_rider.basis.y.dot(_floor_up), 0., 1.))
		_floor_height = bike_in_rider.origin.dot(_floor_up) - .245 * clampf(tilt / 1.43, 0., 1.)
	var speed := smoothstep(0., 54., float(state.get("speed", 0.)))
	var lean := clampf(state.get("lean", 0.), -1., 1.)
	var brake := clampf(state.get("brake", 0.), 0., 1.)
	var tuck := clampf(state.get("tuck", 0.), 0., 1.)
	var contact := clampf(state.get("hit", 0.), 0., 1.)
	# Keep recoil on the side that was struck, even if the next attack
	# changes hands while the body is still recovering.
	if contact > 0. and _impact <= 0.:
		_impact_side = s
	_impact = move_toward(_impact, contact, delta * 14. if delta > 0. else 1.)
	var hit := maxf(_impact, _window(_reaction, 0., .074, .127, .34))
	# Eyes lead the head, then the shoulders turn by a smaller amount.
	# A parked rider checks the road and instruments between glances across.
	var look := float(state.get("look", 0.))
	var nod := 0.
	var shift := 0.
	if state.get("parked", false) and _gesture == &"":
		var cycle := fposmod(float(state.get("time", t)) + .25 * _index, 9.8)
		var near := _window(cycle, 1.06, 1.68, 2.81, 3.54)
		var down := _window(cycle, 5.08, 5.62, 6.12, 6.84)
		var far := _window(cycle, 7.33, 7.78, 8.42, 9.12)
		look = (.86 + .073 * cos(t * 2.)) * near - .38 * far + .04 * sin(t * 1.8)
		nod = .24 * down - .035 * near
		shift = .042 * near - .055 * down - .012 * far
	var freedom := (1. - _gesture_mix) * (1. - mount) * (1. - hit)
	if attack:
		freedom *= 1. - _window(phase, .0, .22, .72, 1.)
	_look = lerpf(_look, look * freedom, 1. - exp(-delta * 9.))
	_nod = lerpf(_nod, nod * freedom, 1. - exp(-delta * 10.))
	_shift = lerpf(_shift, shift * freedom, 1. - exp(-delta * 5.))
	_gear_change = float(state.get("shift",0.)) * freedom
	_ride(delta, t, speed, lean, brake, tuck, hit, attack, s, phase, mount)
	_mounted_basis = basis
	_mounted_speed = absf(float(state.get("speed", 0.)))


# The native crash can place rider and motorcycle at the same origin. Move
# the visible body only, to the open side of the fallen wheel line.
func _clear_bike(bike: Transform3D) -> Vector3:
	var across := bike.basis.y.slide(Vector3.UP)
	if across.length_squared() < .41:
		return Vector3.ZERO
	across = across.normalized()
	var along := across.cross(Vector3.UP)
	var longitudinal := absf(bike.origin.dot(along))
	var lateral := -bike.origin.dot(across)
	var clear := (1. - smoothstep(.86, 1.59, longitudinal)) * (1. - smoothstep(.22, .85, lateral))
	return -across * clampf(.37 + lateral, 0., .55) * clear


func _retract(dt: float, attack: int, side: float, phase: float) -> float:
	# A hit or a new strike can interrupt a swing at full reach. Recover
	# from the actual hand or boot position while winding up the next blow.
	var slot := -1
	if attack:
		slot = (Body.RIGHT if side > 0. else Body.LEFT) + (Body.BOOT if attack == 3 else Body.HAND)
	if _mode != 0:
		_return_limb = -1
	elif _last_swing >= 0 and _last_phase > .15 and (_last_phase < .935 or _follow_through):
		if slot != _last_swing or phase + .06 < _last_phase:
			_return_limb = _last_swing
			_return_time = 0.
			_return_pose = _rig.get_bone_pose(_last_swing)
			_return_hip = _rig.get_bone_pose(Body.HIPS)
			var boot := _last_swing == Body.LEFT + Body.BOOT or _last_swing == Body.RIGHT + Body.BOOT
			# In each chain the bend is two joints before the hand or boot.
			_return_pole = _rig.get_bone_pose(_last_swing - 2).basis.z * (-1. if boot else 1.)
			_return_chest = _rig.get_bone_pose(Body.CHEST).basis
			_return_head = _rig.get_bone_pose(Body.HEAD).basis
	_return_time += dt
	if _return_time >= .137:
		_return_limb = -1
	if slot >= 0 and dt > 0.:
		# Snapshots may enter a clip at its contact frame.
		var continuing := slot == _last_swing and phase + .06 >= _last_phase
		phase = minf(phase, (_last_phase if continuing else 0.) + dt * 3.2)
	_follow_through = attack > 0 and attack != 3 and not _take_weapon and _commit > .13
	_last_swing = slot
	_last_phase = phase
	return phase


func _update_gesture(dt: float, request: StringName, side: float, attack: int, phase: float) -> void:
	if request == &"hit" and request != _previous:
		_impact_side = side
		_reaction = 0.
	_previous = request
	_reaction += dt
	if _mode not in [0, 3] or (attack and phase < .64):
		request = &""
		_gesture_mix = 0.
		_gesture = &""
		_reaction = 1.
	elif request == &"hit":
		request = &""
	_gesture_age += dt
	if request == &"" and _gesture == &"one_arm" and _gesture_age < .34:
		request = _gesture
	if request != _gesture:
		_gesture_mix = move_toward(_gesture_mix, 0., dt * 3.75)
		if _gesture_mix == 0.:
			_gesture = request
			_gesture_side = side
			_gesture_age = dt
	if _gesture == request and request != &"":
		var rise := .237 if request == &"one_arm" else (.53 if request == &"lost" else .372)
		_gesture_mix = move_toward(_gesture_mix, 1., dt / rise)
	if _close:
		var open := smoothstep(.36, .94, _gesture_mix) if _gesture == &"busted" else 0.
		if _model.get_blend_shape_value(0) != open:
			_model.set_blend_shape_value(0, open)


func _weight(name_: StringName) -> float:
	return smoothstep(0., 1., _gesture_mix) if name_ == _gesture else 0.


func _release(side: float) -> float:
	if _gesture == &"busted":
		return _weight(&"busted")
	return _weight(&"win") + _weight(&"one_arm") if side == _gesture_side else 0.


func _arm_pose(bone: int, sign_x: float, shoulder: Vector3, wrist: Vector3, pole: Vector3, glove: Basis) -> Vector3:
	var release := _release(sign_x)
	if release > 0.:
		var age := _gesture_age
		var target := Vector3.ZERO
		var orientation := Basis.IDENTITY
		if _gesture == &"win":
			var pump := _window(age, .39, .53, .57, .76) + .61 * _window(age, .85, 1.02, 1.04, 1.24)
			target = Vector3((.125 + .09 * pump) * sign_x, .557 - .211 * pump,
					-.053 - .107 * pump + .043 * sin(age * 4.))
			orientation = Basis.from_euler(Vector3(2.89 - .26 * pump, -.33 * sign_x, .11 * sign_x))
		elif _gesture == &"one_arm":
			target = Vector3(.32 * sign_x, .126 + .056 * sin(age * 9.), -.166)
			orientation = Basis.from_euler(Vector3(2.72, -.68 * sign_x, .42 * sign_x))
		else:
			target = Vector3(.213 * sign_x, .361 + .016 * sin(age * 3.5 + sign_x), -.128)
			orientation = Basis(Vector3.BACK, -.114 * sign_x) * Basis(Vector3.RIGHT, PI - .055)
		# Move out around the levers before raising the forearm.
		var detour := Vector3(.15 * sign_x, .075, -.072) * sin(PI * release)
		wrist = wrist.lerp(shoulder + target, release) + detour
		pole = pole.lerp(Vector3(.88 * sign_x, -.61, .48), release)
		glove = glove.slerp(orientation, release)
	return _limb(bone, true, shoulder, wrist, pole, glove)


# Support the whole sole, including the toe when the foot rotates through
# vertical. The extent matches the elliptical section of the boot tread.
func _plant_boot(ankle: Vector3, foot: Basis, normal: Vector3, plane: float, weight: float) -> Vector3:
	var n := foot.transposed() * normal
	var extent := pow(pow(.063 * absf(n.x), 1.5) + pow(.137 * absf(n.z), 1.5), 2. / 3.)
	var height := plane + .082 * absf(n.y) + .067 * n.z + extent + .002
	var gap := ankle.dot(normal) - height
	return ankle - normal * (minf(0., gap) + maxf(0., gap) * weight)


func _ride(dt: float, t: float, speed: float, lean: float, brake: float, tuck: float, hit: float,
		attack: int, s: float, p: float, mount: float) -> void:
	var returning := 1. - smoothstep(0., .137, _return_time) if _return_limb >= 0 else 0.
	var wind := _window(p, 0., .253, .262, .52) if attack else 0.
	var strike := _window(p, .19, .51, .60, 1.) if attack else 0.
	var reach := _window(p, .04, .37, .64, 1.) if attack else 0.
	var sweep := smoothstep(.27, .69, p)
	var backhand := _backhand
	var kick := attack == 3
	var swing := -1.0 if backhand else 1.0
	var focus := _commit * (2. - _commit)
	if attack and not kick:
		# The native hit window runs through the third cell. Carry the
		# follow-through into _retract when a rival is within reach.
		strike = lerpf(strike, _window(p, .22, .54, .79, 1.29), focus)
		reach = maxf(reach,strike)
	var twist := s * swing * (.32 * wind - .36 * strike)
	var track := _commit * strike
	var trailing := clampf(_line.z / 1.16,-1.,1.)
	twist -= s * trailing * track * .31
	if _take_weapon:
		wind = 0.
		strike = _window(p,.0,.25,.39,.8)
		reach = _window(p,.0,.23,.61,.98)
		twist = s * (.17 * reach - .43 * strike)
	var transition := 1. - smoothstep(0., .247, _elapsed) if not _mount_from.is_empty() else 0.
	var plant := smoothstep(0., 1., _stand)
	var victory := _weight(&"win")
	var caught := _weight(&"busted")
	var loss := _weight(&"lost")
	var raised := _weight(&"one_arm")
	var recoil := _window(_reaction, .126, .192, .211, .412)
	var hit_side := hit * _impact_side
	var recoil_side := recoil * _impact_side
	var shake := sin(_gesture_age * 7.) * exp(-maxf(_gesture_age - .47, 0.) * 1.6) * loss
	var step := clampf((.57 - mount) / .57, 0., 1.)
	var pickup := 1. - smoothstep(.29, .64, 1. - mount)
	var lift := _window(step, .16, .46, .52, .89)
	var beside := 1. - smoothstep(.11, .78, step)
	var breath := sin(t * 2.86) * .005 + speed * sin(t * 20.2) * .0032
	# Tuck behind the screen on straights. Slide the pelvis inside a turn
	# before moving the upper body, while keeping the outside thigh on the tank.
	var riding := (1. - hit) * (1. - reach) * (1. - _gesture_mix) if _mode == 0 else 0.
	var streamline := speed * riding * (1. - .87 * brake)
	var relaxed := (1. - smoothstep(.02, .4, speed)) * riding
	var corner := smoothstep(.045, .75, absf(lean)) * smoothstep(.05, .52, speed) * riding
	var hang := signf(lean) * corner
	var hip := _seat * Vector3(.085 * lean + .052 * hang - .079 * plant,
			.9 + .013 * absf(lean) - .022 * plant - .01 * corner + .012 * streamline,
			.22 - .018 * brake + .014 * tuck + .044 * streamline + .031 * hit + .028 * _wheelie)
	if mount > 0.:
		var approach := Vector3(-.294 * s, .617, .085)
		var rise := Vector3(-.31 * s, .884, .185)
		var offset := _seat.basis * Vector3(-s * .36 * beside, .219 * lift, 0.)
		hip = (hip + offset).lerp(approach.lerp(rise, smoothstep(.0, .46, 1. - mount)), pickup)
		# Stay crouched until the near boot has taken weight on the peg.
		var max_height := .783 + .389 * smoothstep(.085, .45, step)
		hip -= _floor_up * maxf(0., hip.dot(_floor_up) - _floor_height - max_height)
	hip.x += s * .082 * track - .041 * hit_side
	if backhand and attack==2:
		# Follow the elbow across the bike without stretching the arm.
		twist -= s*.38*track
		hip.x += s*.028*track
	hip.y += .028 * hit + .018 * victory
	var pelvic_rotation := Basis.from_euler(Vector3(-.13 - .1 * tuck, twist * .22 - .06 * hang,
			-.09 * lean - s * (.12 * mount - .17 * lift)))
	var roll := -.17 * lean + .32 * hit_side + s * ((.22 if kick else -.22) * reach - .17 * mount - .34 * pickup * mount)
	roll -= .073 * plant + s * .18 * track + .114 * hang
	var pitch := -.54 - _gear_change * .047 + _shift - .17 * speed - .32 * tuck + .13 * brake + .21 * reach + .25 * hit + breath
	pitch -= .087 * streamline
	pitch += .34 * trailing * track + .11 * plant - .108 * _wheelie - .32 * pickup * mount
	roll += _gesture_side * (.087 * victory + .107 * raised) - .098 * recoil_side
	pitch = lerpf(pitch, -.252, victory)
	pitch = lerpf(pitch, -.097, caught)
	pitch = lerpf(pitch, -.846 + .024 * sin(_gesture_age * 3.), loss)
	pitch -= .103 * recoil
	var turn := -.13 * lean - .07 * hang - .164 * _look + twist - .18 * hit_side + .056 * recoil_side
	turn -= _gesture_side * (.21 * raised + .125 * victory)
	var chest := Basis.from_euler(Vector3(pitch, turn, roll))
	var free_hand := 0.0 if kick else reach
	chest = _anchor(hip, chest, s).slerp(chest, maxf(maxf(free_hand, pickup), _release(s)))
	chest = _anchor(hip, chest, -s).slerp(chest, _release(-s))
	var chin := -.035 - _nod - .106 * relaxed - .072 * _gear_change - .11 * tuck + .084 * streamline
	chin += .16 * hit + 1.5 * breath - .16 * _wheelie - .26 * pickup
	# When looking into the bend on a banked bike, part of that yaw
	# points at the asphalt. Lift the sight line towards the exit.
	var gaze := .3 * lean + .16 * hang + _look
	var horizon := atan(tan(.76 * lean) * sin(gaze))
	chin += clampf(horizon, -.092, .405) * riding * smoothstep(.03, .39, speed)
	var head := Basis.from_euler(Vector3(chin,
			-gaze - s * (.79 * reach + .37 * trailing * track) + .25 * hit_side,
			.18 * lean + .143 * hang - .072 * _look + .45 * hit_side))
	head = head * Basis.from_euler(Vector3(.195 * victory - .462 * loss - .164 * caught - .148 * recoil,
			-.46 * raised * _gesture_side + .23 * shake + .18 * hit_side, -.15 * recoil_side - .09 * loss))
	if returning > 0.:
		hip = hip.lerp(_return_hip.origin, returning)
		pelvic_rotation = pelvic_rotation.slerp(_return_hip.basis, returning)
		chest = chest.slerp(_return_chest, returning)
		head = head.slerp(_return_head, returning)
	if transition > 0.:
		hip = hip.lerp(_mount_from[Body.HIPS].origin, transition)
		pelvic_rotation = pelvic_rotation.slerp(_mount_from[Body.HIPS].basis, transition)
		chest = chest.slerp(_mount_from[Body.CHEST].basis, transition)
		head = head.slerp(_mount_from[Body.HEAD].basis, transition)
	_joint(Body.HIPS, hip, pelvic_rotation)
	_joint(Body.CHEST, hip, chest)
	var neck := _fit * Vector3(0., .582 - .013 * relaxed, -.05)
	neck.y -= .62 * maxf(_fit.y - 1., 0.) * streamline
	_joint(Body.HEAD, hip + chest * neck + head * Vector3(0., .108, -.02), head)
	for side in [Body.LEFT, Body.RIGHT]:
		var sign_x := 1.0 if side == Body.RIGHT else -1.0
		var mirror := Vector3(sign_x, 1, 1)
		var active := sign_x == s
		var pelvis := hip + pelvic_rotation * (Body.HIP * mirror)
		var shoulder := hip + chest * (_shoulder * mirror)
		var foot := _seat.basis * Basis.from_euler(Vector3(-.15, -.055 * sign_x, 0))
		# Roll the left boot about the peg as the transmission changes gear.
		if sign_x < 0. and not (active and kick):
			foot *= Basis(Vector3.RIGHT, .215 * _gear_change)
		var ankle := _seat * (PEG * mirror) - foot * SOLE
		if plant > 0. and sign_x < 0.:
			var out := sin(plant * PI)
			foot = foot.slerp(Basis(Vector3.UP, .28), plant)
			ankle = ankle.lerp(Vector3(-.30, .084, .178), plant) + Vector3(-.078, .029, 0.) * out
		var knee := Vector3(.19 * sign_x + .14 * lean, -.03, -1.)
		var inside := maxf(0., sign_x * hang)
		knee.x += sign_x * (.94 * inside + .25 * (corner - inside))
		if active and kick:
			ankle = ankle.lerp(hip + Vector3(s * .34, -.18, .16), wind)
			var kick_goal := hip + Vector3(s * .9, -.095 + .12 * sweep, .05 - .27 * sweep)
			var flank := Vector3(s * maxf(.64,absf(_line.x)-.10), .91 + _line.y, .06 + .78 * _line.z)
			flank = pelvis + (flank - pelvis).limit_length(Body.UPPER_LEG + Body.LOWER_LEG - .001)
			ankle = ankle.lerp(kick_goal.lerp(flank, _commit), strike)
			knee.y += .53 * reach
			foot = foot.slerp(Basis.from_euler(Vector3(-.12, -.58 * s, .89 * s)), strike)
		if side + Body.BOOT == _return_limb:
			ankle = ankle.lerp(_return_pose.origin, returning)
			foot = foot.slerp(_return_pose.basis, returning)
			knee = knee.lerp(_return_pole, returning)
		if mount > 0.:
			# Load the near peg before the far boot clears the pillion.
			var grounded := 1. - (smoothstep(.055, .204, step) if active else smoothstep(.28, .458, 1. - mount))
			foot = foot.slerp(Basis(Quaternion(Vector3.UP, _floor_up)), grounded)
			if not active:
				ankle = Vector3(-.44 * s, .092, .132).lerp(ankle, 1. - grounded)
			else:
				var over := smoothstep(.30, .76, step)
				var clearance := _window(step, .081, .462, .59, .982)
				ankle = Vector3(-.184 * s, .092, .31).lerp(ankle, over)
				ankle.x -= s * (.079 * sin(TAU * over) + .125 * _window(step, .048, .251, .315, .49))
				# The short racing cowl rises above the saddle by a different
				# amount on each bike. Swing the toe above its highest edge.
				var rise: float = Motorcycles.DATA[_mount_model].rise
				if _mount_model == Motorcycles.M10:
					# Arc out around both side cases before finding the peg.
					ankle.x += s * (.145 * _window(step, .638, .786, .849, .975)
							- .078 * _window(step, .17, .283, .349, .453))
				ankle.y = lerpf(ankle.y, 1.195 + rise, clearance)
				ankle.z = lerpf(ankle.z, .826, clearance)
				knee = knee.lerp(Vector3(.76 * s, .124, -.34), clearance)
				knee.x -= s * 1.47 * _window(1. - mount, .34, .462, .584, .676)
				foot = foot.slerp(Basis.from_euler(Vector3(-.43, -.58 * s, .46 * s)), clearance)
			if transition > 0.:
				ankle = ankle.lerp(_mount_from[side + Body.BOOT].origin, transition)
				foot = foot.slerp(_mount_from[side + Body.BOOT].basis, transition)
				knee = knee.lerp(-_mount_from[side + Body.KNEE].basis.z, transition)
			ankle = _plant_boot(ankle, foot, _floor_up, _floor_height, grounded * (1. - transition))
		_limb(side, false, pelvis, ankle, knee, foot)
		var handle := Vector3(.97, -.085 * sign_x, .224 * sign_x).normalized()
		var across := Vector3(0., .31, .95).slide(handle).normalized()
		var glove := _steer.basis * Basis(handle, across, handle.cross(across))
		var wrist := _steer * (GRIP * mirror) - glove * FIST
		var elbow := Vector3(sign_x * (.79 + .26 * _wheelie), -.56 + .28 * _wheelie, .89)
		elbow += Vector3(sign_x * (.27 * inside - .39 * streamline), -.38 * streamline, .07 * streamline)
		if mount > 0. and active:
			# Brace on the saddle, then lift the glove above the tank as
			# the other hand continues to pull the bike upright.
			var support := _seat * Vector3(-s * .178, .817, .335)
			var brace := 1. - smoothstep(.405, .64, 1. - mount)
			wrist = wrist.lerp(support - glove * FIST, brace)
			wrist += _seat.basis.y * (.48 * brace * (1. - brace))
			elbow = elbow.lerp(Vector3(0., .90, .45), brace)
		if active and attack and not kick:
			var chamber := Vector3(.46,1.28,.078)
			if backhand:
				chamber = Vector3(s * shoulder.x + .062, shoulder.y + .105, -.48)
			var arc := Vector3(.91, 1.44 - .17 * sweep, lerpf(.22, -.31, sweep) * swing)
			if attack >= 4:
				arc.y += .15 - .2 * sweep
				chamber.y += .048 if backhand else .19
			if _take_weapon:
				chamber = Vector3(maxf(.51, s * shoulder.x + .202), shoulder.y + .12, -.24)
				wind = _window(p,.32,.60,.72,.94)
			var target := Vector3(maxf(.58,absf(_line.x)-.16), 1.402 + _line.y, _line.z-.054)
			if attack >= 4:
				target.x -= .33
				target.y += .093
			target.x = maxf(s * shoulder.x + .204, target.x)
			# Limit the outstretched fist before the return. An unreachable
			# target otherwise locks the elbow until the last frames.
			var punch := Basis.from_euler(Vector3(.14, -.52 * s, 1.45 * s))
			var reach_limit := Body.UPPER_ARM + Body.LOWER_ARM + FIST.length() - .001
			var offset := punch * FIST
			var aim := shoulder + (target * mirror + offset - shoulder).limit_length(reach_limit) - offset
			wrist = wrist.lerp(chamber * mirror, wind).lerp((arc * mirror).lerp(aim, focus), strike)
			# Swing around the shoulder as the hand leaves the grip. A
			# straight chord across the shoulder can invert the elbow.
			if not backhand:
				wrist.x += s * .46 * wind * (1. - wind) * (1. - strike)
			var arc_weight := 4. * strike * (1. - strike)
			var width := .16 if backhand or attack >= 4 else .19 * smoothstep(.15, .72, lean * s)
			if _take_weapon:
				width = .07
			wrist += Vector3(s, .37, -.12) * width * arc_weight
			var bend := Vector3(s * .22, -.93, .42)
			if backhand:
				bend = bend.lerp(Vector3(s * .82, -.83, .42), wind)
			if backhand or _take_weapon:
				var guard := Basis.from_euler(Vector3(2.22, .58 * s, 0.))
				punch = guard.slerp(punch, strike)
			elbow = elbow.lerp(bend, reach)
			glove = glove.slerp(punch, reach)
		if side + Body.HAND == _return_limb:
			wrist = wrist.lerp(_return_pose.origin, returning)
			glove = glove.slerp(_return_pose.basis, returning)
			elbow = elbow.lerp(_return_pole, returning)
		if transition > 0.:
			wrist = wrist.lerp(_mount_from[side + Body.HAND].origin, transition)
			glove = glove.slerp(_mount_from[side + Body.HAND].basis, transition)
			elbow = elbow.lerp(_mount_from[side + Body.ELBOW].basis.z, transition)
		elbow += Vector3(sign_x * .27 * loss, -.128 * hit, .159 * recoil)
		var grip := _arm_pose(side, sign_x, shoulder, wrist, elbow, glove)
		if active and attack >= 4:
			if not _gear:
				_gear = Gear.new()
				add_child(_gear)
			_gear.pose(dt, attack, grip, s, wind, strike, 1. - sweep if backhand else sweep, speed * 54.)


func _run(delta: float, t: float, speed: float, waiting: bool) -> void:
	# The native WAIT sequence occupies the recovery after a slide. Start by
	# bracing the palms, draw one knee in, then lift the hips over both feet.
	_step_speed = lerpf(_step_speed, 0. if waiting else speed, 1. - exp(-delta * 12.))
	speed = _step_speed
	var rise := clampf(_elapsed / .49, 0., 1.) if _get_up else 1.
	var push := smoothstep(0., .51, rise)
	var upright := smoothstep(.26, 1., rise)
	var mobile := smoothstep(.14, 4.7, speed) * upright
	var run := smoothstep(1.5, 4.35, speed) * mobile
	var rate := lerpf(6.1, 12.4, run)
	rate = clampf(maxf(rate, speed * 2.39), 6.1, 15.2)
	_run_cycle = fposmod(_run_cycle + delta * rate * mobile, TAU)
	var stride := clampf(speed / rate, .155, .407) * mobile
	var swing := sin(_run_cycle) * mobile
	var bounce := cos(_run_cycle * 2.) * (.023 + .016 * run) * mobile
	var stand_height := .875 + .004 * sin(t * 2.68)
	var hip := Vector3(.024 * swing, lerpf(.160 + .247 * push,
			lerpf(stand_height, .86 - .014 * run, mobile) + bounce, upright), 0.)
	var chest := Basis.from_euler(Vector3(-1.533 + .753 * push + .69 * upright - .18 * run,
			-.213 * swing, -.048 * swing))
	var pelvis := Basis.from_euler(Vector3(-1.567 + .837 * push + .63 * upright,
			.15 * swing, .072 * swing))
	var head := Basis.from_euler(Vector3(-1.215 + .575 * push + .57 * upright,
			-.05 * swing, -.019 * swing))
	if push < 1.:
		var turned := chest * Basis.from_euler(Vector3(.318, -.91 * _falling_side, .06 * _falling_side))
		head = turned.slerp(head, push)
	_joint(Body.HIPS, hip, pelvis)
	_joint(Body.CHEST, hip, chest)
	var neck := hip + chest * (_fit * Vector3(0., .562 - .01 * push, -.025 - .004 * push))
	_joint(Body.HEAD, neck + head * Vector3(0, .1, -.003), head)
	for side in [Body.LEFT, Body.RIGHT]:
		var s := 1.0 if side == Body.RIGHT else -1.0
		var mirror := Vector3(s, 1, 1)
		var forward := s * swing
		var flight := maxf(0., s * cos(_run_cycle)) * mobile
		var lift := flight * (.111 + .131 * run - .096 * forward)
		var foot := Basis.from_euler(Vector3(-.05 - (.39 + .6 * run) * flight, -.073 * s, 0))
		var ankle := Vector3(s * lerpf(.146, .112, mobile), .088 + lift,
				-stride * sin(_run_cycle) * s + .066 * flight + .07 * s * (1. - mobile))
		var planted := smoothstep(.08 if s < 0 else .24, .6 if s < 0 else .76, rise)
		var folded := Vector3(.24 * s, .085, .763 - .021 * s)
		var brace := Vector3(.189 * s, .088, .159 + .194 * s)
		ankle = folded.lerp(brace, planted).lerp(ankle, upright)
		foot = Basis(Vector3.RIGHT, -2.7).slerp(foot, planted)
		ankle = ankle.lerp(_plant_boot(ankle, foot, Vector3.UP, 0., 1. - smoothstep(.0, .23, flight)), planted)
		var knee := Vector3(s * (2.15 - 2.07 * push), -.47 * (1. - push), -push)
		_limb(side, false, hip + pelvis * (Body.HIP * mirror), ankle, knee, foot)
		var shoulder := hip + chest * (_shoulder * mirror)
		var hand := shoulder + Vector3(s * .066, -.548, -.081)
		hand = hand.lerp(shoulder + Vector3(s * .069, -.237 - .173 * forward, -.152 + .283 * forward), run)
		var reach := smoothstep(.24, .85, rise)
		var brace_hand := Vector3(s * .31, .065, -.70 - .045 * s).lerp(Vector3(s * .234, .061, -.50 - .048 * s), push)
		hand = brace_hand.lerp(hand, reach)
		var glove := Basis.from_euler(Vector3(.23 + run * (1.34 - .54 * forward), -.68 * s * (1. - run), 0))
		var pole := Vector3(s * (.74 - .57 * reach), .28 - .72 * run, .87)
		if push < 1.:
			pole = Vector3(.9 * s, -.18, .36).lerp(pole, push)
			glove = Basis(Vector3.RIGHT, 1.52).slerp(glove, push)
		_arm_pose(side, s, shoulder, hand, pole, glove)


func _fall(dt: float, speed: float, clearance: float, sequence: int) -> void:
	# Keep angular momentum across THROWN -> DOWN. A rider still moving
	# when the native slide begins finishes the roll before bracing.
	var age := _fall_age
	var s := _falling_side
	var release := smoothstep(.0, .20, age) if not _entry_pose.is_empty() else 1.
	var launch := smoothstep(.0, .36, age)
	var falling := _mode == 1 and (clearance > .24 or speed > 11. and sequence != 36)
	if _settle_turn < 0.:
		if falling or age < .29:
			var impact_speed := maxf(speed, _mounted_speed * (1. - smoothstep(.16,.53,age)))
			var rate := lerpf(.81, 1.78, smoothstep(5., 42., impact_speed))
			_turns += dt * rate * smoothstep(.08, .28, age)
		else:
			_settle_turn = maxf(1., floorf(_turns + .85))
	if _settle_turn >= 0.:
		var left := absf(_turns - _settle_turn)
		_turns = move_toward(_turns, _settle_turn, dt * lerpf(.31, 1.06, smoothstep(.0, .21, left)))
	var moving := 1. if _settle_turn < 0. else smoothstep(.0, .26, absf(_turns - _settle_turn))
	var roll := s * TAU * _turns
	_spin_weight = move_toward(_spin_weight, moving, dt * 3.25)
	var tumble := _spin_weight * smoothstep(.035, .34, age)
	var skid := smoothstep(.0, 14., speed) * launch * (1. - tumble)
	var ready := smoothstep(.0, .67, _elapsed) if _mode == 2 else 0.
	var pitch := lerpf(-.26, -PI * .5, launch) + .13 * sin(roll + .6) * tumble + .006 * ready
	var yaw := s * (.33 * sin(.73 * age + .54) * tumble + .19 * skid)
	var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, roll + .17 * s * skid)
	var hip := Vector3(0., lerpf(.9, .16, launch), .22 * (1. - launch))
	var chest := frame * Basis.from_euler(Vector3(-.32 * (1. - launch) - .24 * tumble + .025 + .011 * ready,
			.17 * sin(roll - .5) * tumble, -.06 * s * skid))
	var head := chest * Basis.from_euler(Vector3(.318 - .588 * tumble, -.91 * s * (1. - tumble), .06 * s))
	if release < 1.:
		hip = _entry_pose[Body.HIPS].origin.lerp(hip, release)
		frame = _entry_pose[Body.HIPS].basis.slerp(frame, release)
		chest = _entry_pose[Body.CHEST].basis.slerp(chest, release)
		head = _entry_pose[Body.HEAD].basis.slerp(head, release)
	_joint(Body.HIPS, hip, frame)
	_joint(Body.CHEST, hip, chest)
	_joint(Body.HEAD, hip + chest * (_fit * Vector3(0, .562, -.025)) + head * Vector3(0, .10, -.003), head)
	for side in [Body.LEFT, Body.RIGHT]:
		var x := 1.0 if side == Body.RIGHT else -1.0
		var mirror := Vector3(x, 1, 1)
		var shoulder := hip + chest * (_shoulder * mirror)
		var lag := sin(roll + 1.3 * x)
		var guard := frame * Vector3(x * .084, -.095 + .147 * lag, -.305)
		var hand := hip + Vector3(x * (.37 - .06 * ready), -.095, -.7 - .045 * x)
		hand = hand.lerp(shoulder + guard, tumble)
		var glove := Basis(Vector3.RIGHT, 1.52).slerp(frame * Basis(Vector3.RIGHT, .92), tumble)
		var elbow := Vector3(.9 * x, -.18, .36).lerp(frame * Vector3(.9 * x, -.83, .14), tumble)
		var ankle := hip + Vector3(.24 * x, -.075, .763 - .021 * x)
		ankle = ankle.lerp(hip + frame * Vector3(.21 * x, -.54 + .13 * lag, .26 + .13 * lag), tumble)
		var knee := Vector3(2.14 * x, -.47, -.05).lerp(frame * Vector3(x * .51, -.27, -1.), tumble)
		var foot := Basis(Vector3.RIGHT, -2.68).slerp(frame * Basis(Vector3.RIGHT, -.62), tumble)
		if release < 1.:
			hand = _entry_pose[side + Body.HAND].origin.lerp(hand, release)
			glove = _entry_pose[side + Body.HAND].basis.slerp(glove, release)
			elbow = _entry_pose[side + Body.ELBOW].basis.z.lerp(elbow, release)
			ankle = _entry_pose[side + Body.BOOT].origin.lerp(ankle, release)
			foot = _entry_pose[side + Body.BOOT].basis.slerp(foot, release)
			knee = (-_entry_pose[side + Body.KNEE].basis.z).lerp(knee, release)
		_limb(side, true, shoulder, hand, elbow, glove)
		_limb(side, false, hip + frame * (Body.HIP * mirror), ankle, knee, foot)


# Each support is expressed in its joint's own axes. Projecting an ellipsoid
# onto the road normal works through a full roll, including upside down.
func _bottom(joint: Transform3D, center: Vector3, radii: Vector3) -> float:
	var n := joint.basis.transposed() * Vector3.UP
	return joint.origin.y + n.dot(center) - (n * radii).length()


func _place_on_road(clearance: float, dt: float) -> void:
	var hip := _rig.get_bone_pose(Body.HIPS)
	var chest := _rig.get_bone_pose(Body.CHEST)
	var helmet := _rig.get_bone_pose(Body.HEAD)
	# As the rider settles, the flat forearms and boot uppers
	# take over from the outer edges of the protective gear.
	var prone := smoothstep(.65, .98, -hip.basis.y.z) * (1. - _spin_weight)
	var low := _bottom(hip, Vector3(0., .0, .018), Vector3(.191, .125, .154))
	low = minf(low, _bottom(chest, _fit * Vector3(0., .33, .018), _fit * Vector3(.243, .226, .178)))
	# The centre seam stands proud of the chest on the larger suits.
	low = minf(low, (chest * (_fit * Vector3(0., .36, -.171))).y)
	low = minf(low, _bottom(chest, _fit * Vector3(0., .38, .132), _fit * Vector3(.104, .152, .098)))
	low = minf(low, _bottom(helmet, Vector3(0., .019, .007), Vector3(.143, .145, .19)))
	low = minf(low, _bottom(helmet, Vector3(.0, -.082, -.109), Vector3(.107, .071, .094)) + .009 * prone)
	for side in [Body.LEFT, Body.RIGHT]:
		var s := 1. if side == Body.RIGHT else -1.
		var shoulder := _fit * Vector3(.212 * s, .47, -.01)
		low = minf(low, (chest * shoulder).y - .107 * _fit.x)
		var arm := _rig.get_bone_pose(side + Body.ARM)
		var wrist := _rig.get_bone_pose(side + Body.HAND)
		var leg := _rig.get_bone_pose(side + Body.THIGH)
		var knee := _rig.get_bone_pose(side + Body.KNEE)
		var ankle := _rig.get_bone_pose(side + Body.BOOT)
		var shin := _rig.get_bone_pose(side + Body.SHIN)
		low = minf(low, _bottom(arm, Vector3(0., -.116, .0), Vector3(.099, .166, .106)))
		low = minf(low, _rig.get_bone_pose(side + Body.ELBOW).origin.y - .102 + .034 * prone)
		low = minf(low, (wrist * FIST).y - .056)
		low = minf(low, wrist.origin.y - .064)
		low = minf(low, _bottom(leg, Vector3(0., -.14, .0), Vector3(.124, .214, .14)))
		low = minf(low, _bottom(knee, Vector3(0., .0, -.018), Vector3(.083, .091, .099)))
		low = minf(low, (knee * Vector3(.083 * s, .0, -.087)).y - .056)
		low = minf(low, _bottom(shin, Vector3(0., -.193, .0), Vector3(.096, .211, .104)) + .017 * prone)
		var sole := _plant_boot(ankle.origin, ankle.basis, Vector3.UP, 0., 1.)
		# Inverted boots land on their uppers, not on the tread.
		low = minf(low, ankle.origin.y - sole.y + .13 * maxf(0., -ankle.basis.y.y))
		low = minf(low, _bottom(ankle, Vector3(0., -.016, -.038), Vector3(.073, .091, .157)) + .035 * prone)
	# nRise includes the ejection impulse. It is already part of the
	# character root, so avoid adding seat height a second time in flight.
	var shift := .006 + .006 * _spin_weight - low
	if _mode == 3:
		shift = maxf(0., shift - clearance)
	else:
		var start_height := .9 * (1. - smoothstep(.05, .36, _fall_age))
		var target := maxf(start_height, clearance)
		_hip_height = move_toward(_hip_height, target, dt * 8.5)
		_hip_height = maxf(_hip_height, hip.origin.y + shift)
		shift = _hip_height - hip.origin.y - clearance
	_rig.position += _floor_up * shift
